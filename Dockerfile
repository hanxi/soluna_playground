# Soluna Playground · Web(wasm) 版与官网
#
# 五段式：
#   toolchain      emscripten/emsdk 4.0.17（与 soluna 引擎 CI 同版本）+ 构建工具
#   side           extlua side module：round rect 材质 + soluna-vg/svg → bin/wasm/playground.wasm
#   runtime        native + emcc 编出 soluna.js / soluna.wasm，保留 side module 需要的符号
#   site           静态壳 + 运行时 + 游戏文件 → platform/web/dist（试玩页面）
#   official-site  官网 + play/ → /out，_headers 的规则改写到 /play 前缀
#   web-dist       scratch 导出整站，供 Cloudflare Workers 发布
#
# 前提：构建上下文里要带已检出的子模块（make setup）：
#   docker buildx build --target web-dist --output type=local,dest=website/dist .
#
# 国内网络访问 Docker Hub 被墙时走加速站：
#   --build-arg DOCKERHUB=docker1.hanxi.cc
# 离线复用已有 emsdk 镜像（端口已预取）：
#   --build-arg EMSDK_IMAGE=pvz-emsdk:withport

ARG DOCKERHUB=docker.io
ARG EMSDK_IMAGE=${DOCKERHUB}/emscripten/emsdk:4.0.17
ARG UBUNTU_IMAGE=${DOCKERHUB}/library/ubuntu:24.04

# emsdk 官方镜像基于 Ubuntu 22.04，预编译的 luamake / sokol-shdc 需要 glibc ≥ 2.38，
# 所以只取 /emsdk，运行基座换成 24.04。
FROM ${EMSDK_IMAGE} AS emsdk

FROM ${UBUNTU_IMAGE} AS toolchain
COPY --from=emsdk /emsdk /emsdk
# node 目录名随 emsdk 版本变化，升级 EMSDK_IMAGE 时跟着改（构建第一步会验证 emcc）
ENV EMSDK=/emsdk \
        EM_CONFIG=/emsdk/.emscripten \
        PATH=/emsdk:/emsdk/upstream/emscripten:/emsdk/node/22.16.0_64bit/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# git 给 luamake 的版本探测；perl 给 tools/patch_wasm_glue.sh；ninja 是 luamake 后端；
# libatomic1 是 wasm-opt 的运行库；X11/GL 头文件给 native 构建 luamake lua 脚本所需。
RUN apt-get update \
        && apt-get install -y --no-install-recommends git make ninja-build perl python3 \
                ca-certificates libatomic1 libstdc++6 build-essential \
                libgl1-mesa-dev libglu1-mesa-dev libx11-dev libxrandr-dev libxi-dev \
                libxxf86vm-dev libxcursor-dev libasound2-dev libfontconfig1-dev \
        && rm -rf /var/lib/apt/lists/*
RUN emcc --version >/dev/null

WORKDIR /src

# emcc 编 soluna 时会按需拉 emdawnwebgpu port（remote port，从 GitHub releases 下 ~30MB），
# 落在 /emsdk/upstream/emscripten/cache/ports。在 toolchain 层预取，改源码不会让它失效。
RUN set -eu; \
        for i in 1 2 3 4 5 6 7 8; do \
                if echo 'int port_probe;' | emcc --use-port=emdawnwebgpu -x c - -c -o /tmp/port-probe.o; then \
                        break; \
                fi; \
                echo "emdawnwebgpu port 预取失败（第 $i 次），5s 后重试" >&2; \
                sleep 5; \
        done; \
        rm -f /tmp/port-probe.o; \
        test -d /emsdk/upstream/emscripten/cache/ports/emdawnwebgpu

# ---- 两个 wasm 模块共用的引擎源码 ----
FROM toolchain AS engine-source
COPY soluna ./soluna

# 宿主是 submodule 检出时 .git 是指向 .git/modules/… 的文件，构建上下文里没有那个目录，
# luamake 的 git 调用会 fatal。统一删掉。
RUN find . -name .git -prune -exec rm -rf {} +
RUN test -f soluna/3rd/lua/lua.h -a -f soluna/bin/luamake-bin/bin/linux/luamake \
        || { echo "soluna/ 子模块未检出：先跑 make setup" >&2; exit 1; }
RUN chmod +x soluna/bin/luamake-bin/bin/linux/luamake \
        soluna/bin/sokol-tools-bin/bin/linux/sokol-shdc

# ---- extlua side module：材质 + vg/svg → bin/wasm/playground.wasm ----
FROM engine-source AS side
COPY make.lua ./make.lua
COPY src ./src
COPY 3rd/soluna-vg ./3rd/soluna-vg
COPY 3rd/soluna-svg ./3rd/soluna-svg
RUN find 3rd -name .git -prune -exec rm -rf {} +
RUN ./soluna/bin/luamake-bin/bin/linux/luamake -mode release -compiler emcc \
        && test -f bin/wasm/playground.wasm

# ---- wasm 运行时 ----
FROM engine-source AS runtime
# 与 soluna 的 CI 同样的顺序：先编一版 native soluna（只为得到 bin/linux/release/lua，
# emcc 构建跑 lua2c 时要 spawn 它），再跑 -compiler emcc。
RUN cd soluna && ./bin/luamake-bin/bin/linux/luamake -mode release soluna
COPY patches/soluna/0007-wasm-side-module.patch /tmp/wasm-side-module.patch
RUN git -C soluna apply /tmp/wasm-side-module.patch
COPY --from=side /src/bin/wasm/playground.wasm /src/bin/wasm/playground.wasm
RUN cd /src/soluna \
        && SOLUNA_WASM_SIDE_MODULE=/src/bin/wasm/playground.wasm \
        ./bin/luamake-bin/bin/linux/luamake -mode release -compiler emcc

# 收集运行时并修 emcc 4.x 胶水里的 setBindGroup（不修浏览器里必崩）
COPY tools/patch_wasm_glue.sh tools/patch_wasm_glue.sh
RUN set -eu; \
        test -f soluna/bin/emcc/release/soluna.wasm; \
        mkdir -p /out/runtime; \
        cp soluna/bin/emcc/release/* /out/runtime/; \
        sh tools/patch_wasm_glue.sh /out/runtime/soluna.js

# ---- 静态试玩壳：platform/web/dist ----
FROM toolchain AS site
COPY tools/package_release.py tools/prepare_web.py ./tools/
COPY platform/web ./platform/web
COPY platform/branding ./platform/branding
COPY LICENSE main.game icon.lua svgasset.lua ./
COPY app ./app
COPY core ./core
COPY view ./view
COPY material ./material
COPY test/feature ./test/feature
COPY asset ./asset
COPY --from=side /src/bin/wasm ./bin/wasm
COPY --from=runtime /out/runtime /opt/runtime
RUN python3 tools/prepare_web.py --runtime-dir /opt/runtime --wasm bin/wasm/playground.wasm

# ---- 官网 + /play/ ----
FROM ${UBUNTU_IMAGE} AS official-site
WORKDIR /out
COPY website/index.html website/style.css ./
COPY website/art ./art
COPY platform/branding/icon.svg platform/branding/icon-192.png platform/branding/icon-512.png ./
COPY --from=site /src/platform/web/dist/ ./play/
COPY LICENSE licenses/soluna-playground.txt
COPY soluna/LICENSE licenses/soluna.txt
COPY 3rd/soluna-vg/LICENSE licenses/soluna-vg.txt
COPY 3rd/soluna-svg/LICENSE licenses/soluna-svg.txt
COPY 3rd/soluna-vg/3rd/libtess2/LICENSE.txt licenses/libtess2.txt
COPY 3rd/soluna-svg/3rd/nanosvg/LICENSE.txt licenses/nanosvg.txt
COPY asset/font/NotoSansSC-OFL.txt licenses/NotoSansSC-OFL.txt
RUN sed '/^\/[^*]/s|^/|/play/|' play/_headers > _headers && unlink play/_headers

FROM scratch AS web-dist
COPY --from=official-site /out/ /
