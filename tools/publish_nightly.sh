#!/usr/bin/env bash
set -euo pipefail

cd "${1:?缺少 Release 产物目录}"
assets=(soluna-playground-windows-x64.zip soluna-playground-macos-arm64.tar.gz soluna-playground-macos-x64.tar.gz soluna-playground-linux-x64.tar.gz soluna-playground-android.apk soluna-playground-web-offline.zip)
for asset in "${assets[@]}"; do
    test -s "$asset"
done
sha256sum "${assets[@]}" > SHA256SUMS.txt

notes=$(cat <<EOF
每日构建的预发布版本。提交：\`$GITHUB_SHA\`。

- Windows x64：解压运行 \`Play.cmd\`。
- macOS：按 Apple 芯片或 Intel 下载，解压运行 \`Play.command\`。
- Linux x64：Ubuntu 24.04 或兼容发行版，解压运行 \`./play.sh\`。
- Android：原生 APK，支持 Android 10+、OpenGL ES 3.1、arm64-v8a 和 x86_64。
- 离线 Web：解压运行 \`python3 serve.py\`（Windows 用 \`py -3 serve.py\`），用支持 WebGPU 的浏览器打开脚本打印的地址。

官网包含在线试玩入口与各平台说明：[在线试玩](${PLAYGROUND_SITE_URL:-$GITHUB_SERVER_URL/$GITHUB_REPOSITORY}).

[构建日志]($GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID)
EOF
)

tag=nightly
staging="nightly-draft-$GITHUB_RUN_ID"
timestamp=$(date -u '+%Y-%m-%d %H:%M UTC')
release_state() {
    gh api --paginate "repos/$GITHUB_REPOSITORY/releases?per_page=100" \
        --jq ".[] | select(.tag_name == \"$1\") | if .draft then \"draft\" elif .prerelease then \"prerelease\" else \"stable\" end"
}

staged=$(release_state "$staging")
if [[ "$staged" == draft ]]; then
    gh release delete "$staging" --repo "$GITHUB_REPOSITORY" --yes
fi
previous=$(release_state "$tag")
if [[ -n "$previous" && "$previous" != prerelease ]]; then
    echo "已有同名的非预发布 Release：$tag" >&2
    exit 1
fi
if [[ -z "$previous" ]]; then
    ref=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$tag" \
        --jq ".[] | select(.ref == \"refs/tags/$tag\") | .object.sha")
    if [[ -n "$ref" && "$ref" != "$GITHUB_SHA" ]]; then
        echo "同名标签 $tag 指向另一个提交，且没有关联的 Nightly Release" >&2
        exit 1
    fi
fi

# 所有附件先传完，再切换固定的 nightly 下载地址。
gh release create "$staging" "${assets[@]}" SHA256SUMS.txt --repo "$GITHUB_REPOSITORY" \
    --target "$GITHUB_SHA" --title "Nightly $timestamp" --notes "$notes" --draft --prerelease --latest=false
if [[ "$previous" == prerelease ]]; then
    gh release delete "$tag" --repo "$GITHUB_REPOSITORY" --cleanup-tag --yes
fi
gh release edit "$staging" --repo "$GITHUB_REPOSITORY" --tag "$tag" --target "$GITHUB_SHA" \
    --draft=false --prerelease --latest=false
# Release publishing can finish before the tag ref is visible to the API.
for attempt in 1 2 3 4 5; do
    if published=$(gh api "repos/$GITHUB_REPOSITORY/git/ref/tags/$tag" --jq .object.sha) &&
        [[ "$published" == "$GITHUB_SHA" ]]; then
        break
    fi
    if [[ "$attempt" != 5 ]]; then
        sleep 3
    fi
done
if [[ "$published" != "$GITHUB_SHA" ]]; then
    echo "Nightly 标签指向 ${published:-<未查到>}，预期是 $GITHUB_SHA" >&2
    exit 1
fi
printf '[Nightly 预发布](%s/%s/releases/tag/nightly)\n' "$GITHUB_SERVER_URL" "$GITHUB_REPOSITORY" >> "$GITHUB_STEP_SUMMARY"
