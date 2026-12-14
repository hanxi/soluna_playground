验证一些关于 [soluna](https://github.com/cloudwu/soluna) 的想法.

[core](./core) 是一些可以复用的核心库.

![Component Showcase](./asset/screenshot/component_showcase.png)

## SVG 图标与矢量预览

UI 图标不再是 PNG 图标字体，而是 `asset/icons/*.svg` 里的矢量资源：

```
svg 文本 --ext.svg--> path 表 --ext.vg--> 三角形 --soluna.load_shapes--> shape bank
```

- `svgasset.lua` 负责把目录里的 `*.svg` 编译成引擎的 shape id，并算出并集 bbox。
- `icon.lua` 是图标集（`icon.init "asset/icons"`），`view/icon.lua` 用 `matshape`
  按 `view.batch:layer` 的缩放绘制，几何保持在 svg 单位里，因此任意放大都只有
  1 物理像素的抗锯齿边，不会糊。
- `view/svg_preview.lua` 是预览页：左栏选资源，中间棋盘格舞台上按像素尺寸放大
  （按钮或鼠标滚轮），底部是同一份几何在 12~96 px 下的对照。
  额外把任意 `*.svg` 丢进 `asset/svg/` 也会出现在 `svg assets` 分组里。

### 临时看一段 svg（不用改代码）

不需要往仓库里放文件，两种方式都能即时把 svg 编译进 shape bank，
并作为 `input` 分组里的一项被选中：

- **粘贴**：把 svg 文本复制到系统剪贴板，在窗口里按 `Ctrl+V`（macOS `Cmd+V`）。
  走引擎的 `clipboard_pasted` 事件，文本直接在事件里，不经过文件。
- **拖放**：把 `.svg` 文件拖到窗口上，走 `files_dropped` 事件拿到绝对路径，
  再由 `soluna.file` 读内容。

两种来源最后都汇到 `svgasset.load_string(text, name)`：
`ext.svg` 解析 → `ext.vg` 三角化 → `soluna.load_shapes` 注册形状，
失败时只在页脚状态行报一句（例如 `clipboard is not a svg: no path found`），
当前选中的资源保持不变。预览页统一用单色绘制几何，方便看填充规则和描边宽度，
不还原 svg 自身的配色。

拖放需要在设置里打开 `enable_dragndrop`（`test.dl` 已经打开），
`clipboard_size` 决定一次能粘贴多长的文本（这里 64 KB）。

运行预览页：

```sh
TEST_KIND=feature TEST_NAME=svg_preview ../../bin/linux/release/soluna test.dl
```

## 接入 [soluna-vg](https://github.com/hanxi/soluna-vg) / [soluna-svg](https://github.com/hanxi/soluna-svg)

两个模块的 C 源码直接编进 `playground.so`（`make.lua` 里的 `vg_dir` / `svg_dir`），
所以 `require "ext.vg"` / `require "ext.svg"` 不需要额外的 `package.cpath`。

目录布局（`soluna` 指向引擎 checkout；`soluna-vg` / `soluna-svg` 分别是上面两个仓库的 clone）：

```
<engine>/
  modules/
    soluna-vg/           shape_tess.c lvg.c + 3rd/libtess2
    soluna-svg/          svgparse.c lsvg.c + 3rd/nanosvg
    soluna_playground/
      soluna -> ../..    (symlink, 也可以用 submodule)
```

构建：

```sh
# 1. 引擎（产出 bin/linux/release/soluna）
cd <engine> && ./bin/luamake-bin/bin/linux/luamake -mode release soluna

# 2. 本仓库（产出 playground.so，需要 C 编译器 + 引擎的 sokol-shdc）
cd modules/soluna_playground && ../../bin/luamake-bin/bin/linux/luamake -mode release

# 3. 运行（`extlua_preload` 在启动时按 cwd 找 playground.so，所以在仓库目录里跑）
../../bin/linux/release/soluna test.dl
```

`material/rounded_rect.lua` 已经换成新的 extlua material API（`soluna.material.ext`
+ `materialapi.h` 的 hook 表），payload 固定 12 字节，因此圆角矩形的描边颜色跟随
填充色（`border` 只影响 `border_width`）。
