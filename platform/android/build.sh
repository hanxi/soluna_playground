#!/usr/bin/env bash
# 用 Android SDK / NDK 构建原生 APK。工作目录必须为空，签名密钥由调用方提供
# （PLAYGROUND_ANDROID_KEYSTORE_BASE64 或 PLAYGROUND_ANDROID_KEYSTORE；都没有时退回 debug keystore）。
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
work=$(realpath -m "${1:?用法：platform/android/build.sh 工作目录 APK路径}")
output=$(realpath -m "${2:?缺少 APK 输出路径}")
mkdir -p "$work" "$(dirname "$output")"
if [[ -n $(ls -A "$work") ]]; then
    echo "Android 工作目录需为空：$work" >&2
    exit 1
fi

sdk=${ANDROID_SDK_ROOT:-${ANDROID_HOME:?需要 Android SDK}}
ndk="$sdk/ndk/28.2.13676358"
tools="$sdk/build-tools/35.0.0"
android_jar="$sdk/platforms/android-35/android.jar"
soluna=${PLAYGROUND_SOLUNA_SOURCE:-$root/soluna}
host_lua=${PLAYGROUND_HOST_LUA:-$root/build/bin/lua}
abis=${PLAYGROUND_ANDROID_ABIS:-arm64-v8a x86_64}
jobs=${PLAYGROUND_BUILD_JOBS:-$(nproc 2>/dev/null || echo 4)}
strip="$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip"

for abi in $abis; do
    cmake -S platform/android -B "$work/$abi" -G Ninja \
        -DCMAKE_TOOLCHAIN_FILE="$ndk/build/cmake/android.toolchain.cmake" \
        -DANDROID_ABI="$abi" -DANDROID_PLATFORM=android-29 -DANDROID_STL=c++_static \
        -DCMAKE_BUILD_TYPE=Release -DSOLUNA="$soluna" -DHOST_LUA="$host_lua"
    cmake --build "$work/$abi" --parallel "$jobs"
    mkdir -p "$work/package/lib/$abi"
    for lib in playgroundengine playground; do
        "$strip" --strip-unneeded "$work/$abi/lib$lib.so" -o "$work/package/lib/$abi/lib$lib.so"
    done
done

cp -R platform/android/res "$work/res"
python3 tools/package_release.py android-icon "$work/res"
"$tools/aapt2" compile --dir "$work/res" -o "$work/resources.zip"
"$tools/aapt2" link -I "$android_jar" --manifest platform/android/AndroidManifest.xml \
    --version-code "${PLAYGROUND_ANDROID_VERSION_CODE:-1}" --version-name "${PLAYGROUND_ANDROID_VERSION_NAME:-nightly}" \
    -o "$work/unsigned.apk" "$work/resources.zip"
python3 tools/package_release.py android-assets "$work/unsigned.apk"
mkdir -p "$work/classes"
javac --release 8 -cp "$android_jar" -d "$work/classes" platform/android/GameActivity.java
"$tools/d8" --min-api 29 --lib "$android_jar" --output "$work/package" \
    "$work/classes/cc/hanxi/playground/GameActivity.class"
(cd "$work/package" && zip -q -0 -r "$work/unsigned.apk" classes.dex lib)
"$tools/zipalign" -P 16 -f 4 "$work/unsigned.apk" "$work/aligned.apk"

sign() {
    "$tools/apksigner" sign --ks "$1" --ks-key-alias "$2" \
        --ks-pass env:PLAYGROUND_ANDROID_STORE_PASSWORD --key-pass env:PLAYGROUND_ANDROID_KEY_PASSWORD \
        --v4-signing-enabled false --out "$output" "$work/aligned.apk"
}

if [[ -n ${PLAYGROUND_ANDROID_KEYSTORE_BASE64:-} ]]; then
    printf '%s' "$PLAYGROUND_ANDROID_KEYSTORE_BASE64" | base64 --decode > "$work/keystore.jks"
    : "${PLAYGROUND_ANDROID_STORE_PASSWORD:?设置了 KEYSTORE_BASE64 就需要 STORE_PASSWORD}"
    : "${PLAYGROUND_ANDROID_KEY_PASSWORD:?设置了 KEYSTORE_BASE64 就需要 KEY_PASSWORD}"
    export PLAYGROUND_ANDROID_STORE_PASSWORD PLAYGROUND_ANDROID_KEY_PASSWORD
    sign "$work/keystore.jks" "${PLAYGROUND_ANDROID_KEY_ALIAS:-playground-nightly}"
else
    export PLAYGROUND_ANDROID_STORE_PASSWORD=${PLAYGROUND_ANDROID_STORE_PASSWORD:-android}
    export PLAYGROUND_ANDROID_KEY_PASSWORD=${PLAYGROUND_ANDROID_KEY_PASSWORD:-android}
    sign "${PLAYGROUND_ANDROID_KEYSTORE:-$HOME/.android/debug.keystore}" "${PLAYGROUND_ANDROID_KEY_ALIAS:-androiddebugkey}"
fi
"$tools/apksigner" verify "$output"
"$tools/zipalign" -c -P 16 4 "$output"
