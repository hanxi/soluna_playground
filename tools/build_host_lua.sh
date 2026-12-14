#!/bin/sh
# 用引擎自带的 lua 源码编出宿主 lua（platform/android 跑 lua2c / datalist2c 需要）。
# 输出默认在 build/bin/lua，可用 PLAYGROUND_HOST_LUA 覆盖。
set -eu

root=$(cd "$(dirname "$0")/.." && pwd)
cc=${CC:-cc}
src="$root/soluna/3rd/lua"
out=${PLAYGROUND_HOST_LUA:-$root/build/bin/lua}

if [ ! -f "$src/lua.c" ]; then
        echo "缺少 soluna/3rd/lua，请先跑 make setup" >&2
        exit 1
fi

mkdir -p "$(dirname "$out")"
files="$src/lua.c"
for f in "$src"/*.c; do
        case "$(basename "$f")" in
                onelua.c | lua.c | ltests.c) continue ;;
        esac
        files="$files $f"
done

case "$(uname -s)" in
        Darwin) defs="-DLUA_USE_MACOSX"; ldflags=""; libs="-lm" ;;
        MINGW* | MSYS* | CYGWIN*) defs="-DLUA_USE_WINDOWS"; ldflags=""; libs="-lm" ;;
        *) defs="-DLUA_USE_LINUX"; ldflags="-Wl,-E"; libs="-lm -ldl" ;;
esac

# shellcheck disable=SC2086
"$cc" -O2 -std=c99 $defs $ldflags -o "$out" $files $libs
echo "host lua: $out"
