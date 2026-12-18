在 [Soluna](https://github.com/cloudwu/soluna) 引擎上验证 UI/渲染想法的小型 playground：
响应式 Lua UI 组件库、真矢量 SVG 预览、View 性能基准，同一份代码可以发布到
Web(wasm)、Android、macOS、Windows、Linux。

- 官网与在线试玩：<https://github.com/hanxi/soluna_playground>（Nightly 构建会部署到 Cloudflare Workers）
- 每日 Nightly 下载：<https://github.com/hanxi/soluna_playground/releases/tag/nightly>

![Component Showcase](./asset/screenshot/component_showcase.png)

## 快速开始

仓库用三个 submodule 固定依赖。引擎 `soluna/` 使用上游 [cloudwu/soluna](https://github.com/cloudwu/soluna)，
`3rd/soluna-vg/` 和 `3rd/soluna-svg/` 分别带有
libtess2 和 nanosvg。默认检出的是本仓库记录的各个提交。

本地联调时，引擎和 VG 要使用同一份 `extlua/shape_geo.h`。当前 v1 几何头为 12 字节，
依次存储版本、顶点数和格式。更新时需同步重编引擎和 Playground 扩展。

```sh
git submodule update --init --recursive     # 或 make setup

make run       # 编引擎 + playground.so，启动发布入口 main.game
make test      # 跑 test.dl 的 smoke 用例
# Linux 下单独验证 SVG 预览缩小、放大后能正常绘制
TEST_KIND=feature TEST_NAME=svg_zoom ./soluna/bin/linux/release/soluna test.dl
```

`main.game` 是发布入口：顶部三个标签页切换
**Components**（`test/feature/components_showcase.lua`）、
**SVG Preview**（`view/svg_preview.lua`）、
**Performance**（`test/feature/performance_root.lua`），三个页面按需创建并缓存。
`test.dl` 保留给原来的 `TEST_KIND` / `TEST_NAME` 无头用例，不受发布入口影响。

组件页随窗口宽度切换一至三列。内容超出窗口时，可用鼠标滚轮、上下滑动或拖动右侧滚动条浏览。
窄屏下 SVG 预览用顶部左右箭头切换资源，性能页将统计面板移到标题下方。

## SVG 图标与矢量预览

UI 图标不再是 PNG 图标字体，而是 `asset/icons/*.svg` 里的矢量资源：

```
svg 文本 --ext.svg--> path 表 --ext.vg--> 三角形 --soluna.load_shapes--> 网格 ID
```

- `ext.svg` 输出 `0xAARRGGBB` 颜色。`svgasset.lua` 按顺序将各部件的几何字符串交给
  `soluna.load_shapes`，保留颜色和包围盒用于绘制和布局。
- `icon.lua` 是图标集（`icon.init "asset/icons"`），`view/icon.lua` 用 `matshape`
  按 `view.batch:layer` 的缩放绘制，几何保持在 SVG 坐标里。
- `view/svg_preview.lua` 是预览页：左栏选资源，中间棋盘格舞台上按像素尺寸放大
  （按钮或鼠标滚轮）。单采样模式下，舞台和缩略图分别复用 1568 × 1568 和
  1568 × 1296 的离屏纹理。缩放只重绘舞台，按预览尺寸使用 8×、4×、3× 或 2× 的线性超采样倍率。
  多重采样模式或无法创建超采样网格时，预览直接绘制带抗锯齿边缘的网格。
  `svg assets` 分组包含 `asset/svg/` 下的文件和现有的 Soluna 标志。
  [Ghostscript Tiger SVG](https://commons.wikimedia.org/wiki/File:Ghostscript_Tiger.svg)
  的来源和 AGPL-3.0-or-later 许可见 [tiger-license.txt](asset/svg/tiger-license.txt)。

### 渐变预览

在 **SVG Preview** 里选 **gradient**，可以看到星球的径向渐变、星环的多色线性渐变和
两端透明的高光描边。粘贴或拖放的 SVG 也走同一条路径。

`svgasset.lua` 用 `svg.parse(text, { gradients = true })` 保留色标与变换。
`view/svg_gradient.lua` 将每个渐变部件画到白色遮罩上，并在纹理最后一行写入 256 个色样。
`material/gradient.lua` 注册的扩展材质按原绘制顺序采样遮罩和色带，支持
`pad`、`repeat`、`reflect`。纯色部件继续用 Shape 绘制。

预览按需分配并复用最多 8 张 1024 × 1025 的离屏纹理，每张约 4 MiB。超过上限或
变换超出定点表示范围时，相关部件退回首色标并在页脚提示。径向渐变只支持同心模式。
建议用百分比写包围盒坐标，用 `stop-opacity` 设置渐变透明度。

### 临时看一段 svg（不用改代码）

不需要往仓库里放文件，两种方式都能即时将 SVG 转换为三角网格并加载到渲染器中，
并作为 `input` 分组里的一项被选中：

- **粘贴**：把 svg 文本复制到系统剪贴板，在窗口里按 `Ctrl+V`（macOS `Cmd+V`）。
  走引擎的 `clipboard_pasted` 事件，文本直接在事件里，不经过文件。
- **拖放**：把 `.svg` 文件拖到窗口上，走 `files_dropped` 事件拿到绝对路径，
  再由 `soluna.file` 读内容。

两种来源最后都汇到 `svgasset.load_string(text, name)`：
`ext.svg` 解析 → `ext.vg` 三角化 → `soluna.load_shapes` 注册形状，
失败时只在页脚状态行报一句（例如 `clipboard is not a svg: no path found`），
当前选中的资源保持不变。图标用主题色绘制，其余 SVG 显示各自的填充和描边颜色。
渐变使用解析器返回的首个色标颜色。

拖放需要打开 `enable_dragndrop`。`main.game` 和 `test.dl` 将 `max_dropped_files` 设为 16，
每次拖放触发一次 `files_dropped(files)`，路径按拖放顺序用 `|` 拼成字符串。
若任一路径包含 `|`，引擎会报错并拒绝整批文件。
`clipboard_size` 决定一次能粘贴多长的文本（这里 64 KB）。Web 端仅能获取文件名，无法直接读取本地文件。
Web 与 Android 页面会隐藏粘贴和拖放提示。

## 目录结构

```
soluna/                 引擎 submodule（需要 patches/soluna/0006-android-native.patch 才能编 Android）
3rd/soluna-vg/          shape_tess.c lvg.c + 3rd/libtess2
3rd/soluna-svg/         svgparse.c lsvg.c + 3rd/nanosvg
app/main.lua            发布入口：顶栏标签 + 页面缓存 + 输入/触摸路由
view/ core/ material/   UI 组件、布局、图标与圆角材质
test/feature/           三个 demo 页面（test_*.lua 是 smoke/feature 用例，不进发布包）
platform/branding/      应用图标（icon.svg 矢量源稿 + icon-192/512.png + icon.ico）
platform/web/           纯静态 Web 试玩壳（index.html / main.js / style.css / _headers / serve-offline.py）
platform/android/       CMake + NativeActivity host + build.sh，NativeActivity 壳
patches/soluna/         引擎本地补丁（Android 原生构建）
website/                官网静态页、截图、部署与 Secrets 说明
tools/                  打包（package_release.py）、Web 组装（prepare_web.py）、发布（publish_nightly.sh）
```

`material/rounded_rect.lua` 使用新的 extlua material API（`soluna.material.ext` +
`materialapi.h` 的 hook 表），payload 固定 12 字节，因此圆角矩形的描边颜色跟随
填充色（`border` 只影响 `border_width`）。

## 多平台构建

- **桌面（Linux / macOS / Windows）**：`make engine playground` 后运行
  `python3 tools/package_release.py desktop <linux|macos|windows> <输出文件>`。
  Windows 需要 MSVC 与 `-compiler msvc -crt static`（见 `.github/workflows/nightly.yml`）。
- **Web(wasm)**：`make web-dist` 用 Docker 构建整站到 `website/dist`（官网在 `/`，
  试玩在 `/play/`）；已有 emcc 环境时可用 `make web-ext` 本地构建运行时、扩展和静态壳。
  试玩页需要 COOP/COEP 响应头（pthread / SharedArrayBuffer），Cloudflare 用根目录
  `_headers`，离线包里的 `serve.py` 会在响应里加上。
- **Android**：`make android`（需要 `ANDROID_SDK_ROOT`、NDK 28.2.13676358、platform 35、
  build-tools 35.0.0、JDK 17 与 Pillow）。签名相关的环境变量：
  `PLAYGROUND_ANDROID_KEYSTORE_BASE64` / `PLAYGROUND_ANDROID_STORE_PASSWORD` /
  `PLAYGROUND_ANDROID_KEY_PASSWORD`（别名 `playground-nightly`），未提供时退回 debug 签名。
- **官网与部署**：`make deploy` 调用 `wrangler@4 deploy` 发布 `website/dist`；
  GitHub Secrets / Variables 列表见 [website/README.md](./website/README.md)。

Nightly 工作流（`.github/workflows/nightly.yml`）每天北京时间 08:17 从 `main` 构建全部平台，
上传附件和 `SHA256SUMS.txt` 到固定 `nightly` 预发布，再部署官网与在线试玩。

## 应用图标

`platform/branding/icon.svg` 采用 Soluna Android 示例的 `launcher_icon.svg`，原设计来自
[yuchanns 在讨论区 #61 发布的图标](https://github.com/cloudwu/soluna/discussions/61)。源稿栅格化为
`icon-192.png` / `icon-512.png` / `icon.ico` 分发给各平台；桌面窗口图标由 `app/main.lua`
用 `soluna.set_icon` 设置，Android 用 `icon-512.png` 生成自适应图标。

## License

[Apache-2.0](./LICENSE)（引擎 Soluna、soluna-vg、soluna-svg 为 MIT）。

各平台的游戏界面共用 [Noto Sans SC Regular](./asset/font/NotoSansSC-Regular.ttf)。
字体文件原样取自 [pvz-online 的字体目录](https://github.com/hanxi/pvz-online/tree/f8455cce45bb727a12eeb72a17e88b315b7721ed/assets/fonts)，
按 SIL Open Font License 1.1 分发。[版权声明和完整授权](./asset/font/NotoSansSC-OFL.txt)
也随桌面包、Android APK、离线 Web 包和在线站点提供。
