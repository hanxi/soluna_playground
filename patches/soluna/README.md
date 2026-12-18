# soluna 本地补丁

引擎子模块 `soluna/` 固定到 [cloudwu/soluna](https://github.com/cloudwu/soluna) 的提交。桌面和 Web 构建直接使用上游源码。

## `0006-android-native`

原版 `entry.c` 在 NDK 下匹配 `__linux__`，选择桌面 OpenGL 和 X11 IME；用 Android 工具链
编译未补丁的 `src/entry.c` 会触发 Sokol 的 `unknown 3D API selected for Android`。Sokol
还会在 NativeActivity 启动时用空参数调用 `sokol_main`，而 APK 路径与 extlua 的搜索目录
必须由应用侧传入。

补丁改用 Sokol 自带的 NativeActivity 与 OpenGL ES 3.1，把启动参数交给项目侧的
`platform/android/host.c`，系统字体与手柄走无设备的默认分支，URL 打开交给 Activity。
着色器、打包、APK 资源读取与签名都在项目侧（见 `platform/android/`）。

`make engine-patches` 和 Android 构建使用这份补丁。
上游若支持独立的 Android 启动参数和 GLES 后端即可删除。

## 约定

- 不改 `soluna/` 内容；补丁放本目录，按文件名顺序幂等应用。
- 改补丁后验证干净树能打上：

  ```sh
  git -C soluna apply --check "$PWD/patches/soluna/0006-android-native.patch"
  ```
