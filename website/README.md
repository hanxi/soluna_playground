# 官网与 Nightly 发布

`website/` 放官网静态页，`platform/web/` 放纯静态 Web 试玩壳（不依赖 Vite / Node）。
Docker 的 `web-dist` 阶段把两者合成一个静态站点：官网在 `/`，试玩在 `/play/`。

```sh
make web-dist       # 构建官网和试玩到 website/dist（docker buildx）
npx wrangler@4 login
make deploy         # 部署已有的 website/dist，缺失时自动构建
```

本地离线查看打出来的站点：`cd website/dist && python3 -m http.server 8090`，打开
`http://127.0.0.1:8090/`（pthread 需要的 COOP/COEP 头在 Cloudflare 上由 `_headers` 给出；
本地直接跑试玩请用离线包里的 `serve.py`，它会加上同样的响应头）。

## 应用图标

[图标 SVG 源稿](../platform/branding/icon.svg) 采用 Soluna Android 示例的 `launcher_icon.svg`，
原设计来自 [yuchanns 在讨论区 #61 发布的图标](https://github.com/cloudwu/soluna/discussions/61)。
官网和试玩页直接用作 favicon，同目录下的 `icon-192.png` 和 `icon-512.png` 是栅格化结果。

- 桌面端 `app/main.lua` 用 `icon-192.png` 调 `soluna.set_icon` 设置窗口图标
- Android 打包时用 `icon-512.png` 生成自适应启动器前景图（`package_release.py android-icon`）
- Windows 包附带 `icon.ico`

改了 SVG 之后用 librsvg 或 cairosvg 重新生成 PNG：

```sh
for size in 192 512; do
  rsvg-convert -w "$size" -h "$size" platform/branding/icon.svg \
    -o "platform/branding/icon-$size.png"
done
```

## GitHub Actions

每天北京时间 08:17 从 `main` 构建，也可以在 **Actions → Nightly → Run workflow** 手动运行。
所有平台构建成功后，上传全部附件和 `SHA256SUMS.txt`，更新固定的
[`nightly` 预发布](https://github.com/hanxi/soluna_playground/releases/tag/nightly)，
再把同一次构建的 Web 产物部署到 Cloudflare Workers。

```sh
gh workflow run nightly.yml --ref main
```

需要在仓库 **Settings → Secrets and variables → Actions** 手动配置：

| 类型 | 名称 | 用途 |
| --- | --- | --- |
| Secret | `CLOUDFLARE_API_TOKEN` | Cloudflare Workers Scripts 编辑权限 |
| Secret | `CLOUDFLARE_ACCOUNT_ID` | Cloudflare 账号 ID |
| Secret | `PLAYGROUND_ANDROID_KEYSTORE_BASE64` | Android 签名库 Base64（见下节） |
| Secret | `PLAYGROUND_ANDROID_STORE_PASSWORD` | 签名库密码 |
| Secret | `PLAYGROUND_ANDROID_KEY_PASSWORD` | 签名密钥密码 |
| Variable | `PLAYGROUND_DEMO_URL` | 可选；绑定自定义域名时填官网根 URL，供部署自检 |

`wrangler.jsonc` 托管 `website/dist`（Worker 名 `soluna-playground`），缺文件返回 404。

## 下载与启动

| 平台 | Nightly 附件 | 启动方式 |
| --- | --- | --- |
| Windows x64 | `soluna-playground-windows-x64.zip` | 解压到可写目录，运行 `Play.cmd` |
| macOS Apple 芯片 | `soluna-playground-macos-arm64.tar.gz` | 解压，运行 `Play.command` |
| macOS Intel | `soluna-playground-macos-x64.tar.gz` | 解压，运行 `Play.command` |
| Linux x64 | `soluna-playground-linux-x64.tar.gz` | Ubuntu 24.04 或兼容系统，运行 `./play.sh` |
| Android | `soluna-playground-android.apk` | Android 10+，OpenGL ES 3.1，支持 arm64-v8a 和 x86_64 |
| 离线 Web | `soluna-playground-web-offline.zip` | 解压后运行 `python3 serve.py`（Windows 用 `py -3 serve.py`），在支持 WebGPU 的浏览器打开 `http://127.0.0.1:8090/play/` |

## Android 签名

在仓库配置以下 Secret，连续的 Nightly APK 就能用同一张证书覆盖安装；别名固定为
`playground-nightly`。

- `PLAYGROUND_ANDROID_KEYSTORE_BASE64`：签名库（JKS）的 Base64 内容
- `PLAYGROUND_ANDROID_STORE_PASSWORD`：签名库密码
- `PLAYGROUND_ANDROID_KEY_PASSWORD`：签名密钥密码

未配置签名库时，CI 退回 runner 的 debug 签名，不同次构建的签名不同，需要先卸载旧包
（会清除应用数据）。
