#!/bin/bash
set -euo pipefail
app="${1:?Expected app bundle}"
identifier="${2:-local.blackteachan.K70Pulse}"
# 只读取指纹文本，不执行本地配置。
identity="${K70_SIGN_ID:-}"
config="$(dirname "$0")/.k70-sign-id"
if [[ -z "$identity" && -f "$config" ]]; then
    identity=$(cat "$config")
fi
if [[ "$identity" != "-" && ! "$identity" =~ ^[a-fA-F0-9]{40}$ ]]; then
    echo "请在 .k70-sign-id 或 K70_SIGN_ID 中指定 40 位证书指纹。临时构建请用 K70_SIGN_ID=- ./build.sh" >&2
    exit 1
fi
case "$identifier" in
    local.blackteachan.K70Pulse|local.blackteachan.K70Pulse.AudioUpdateTest) ;;
    *) exit 1 ;;
esac
test "$(/usr/bin/plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = "$identifier"
if [[ "$identity" == "-" ]]; then
    if [[ "$identifier" == *.AudioUpdateTest ]]; then
        echo "签名更新测试需要固定的签名证书。" >&2
        exit 1
    fi
    /usr/bin/codesign --force --timestamp=none --sign - "$app"
    /usr/bin/codesign --verify --strict --deep "$app"
    exit 0
fi
/usr/bin/codesign --force --timestamp=none --sign "$identity" "$app"
rule="identifier \"$identifier\" and certificate leaf = H\"$identity\""
/usr/bin/codesign --verify --strict --deep --verbose=1 -R="$rule" "$app"
/usr/bin/codesign -d -r- "$app"
