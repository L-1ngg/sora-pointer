#!/bin/sh
set -eu
cd "$(dirname "$0")"

version=$(cat ../VERSION)
tag=${SORA_TAG:-v$version}
case "$tag" in
    *[!a-z0-9.-]*) printf '%s\n' '版本标签包含无效字符。' >&2; exit 1 ;;
esac
if [ "${tag%%-*}" != "v$version" ] ||
   ! printf '%s\n' "$tag" | grep -Eq '^v(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}(-(alpha|beta|rc)\.[1-9][0-9]*)?$'; then
    printf '标签 %s 应与 VERSION 一致，可选后缀为 -alpha.N、-beta.N、-rc.N，N 从 1 开始。\n' "$tag" >&2
    exit 1
fi
build=${SORA_BUILD_NUMBER:-}
if [ -z "$build" ]; then
    if [ -e ../.git ]; then build=$(git rev-list --count HEAD); else build=1; fi
fi
case "$build" in
    0*|*[!0-9]*|'') printf '%s\n' '构建号必须是正整数。' >&2; exit 1 ;;
esac
identifier=local.SoraPointer.Trial
mode=${1-app}
if [ "$#" -gt 1 ]; then mode=invalid; fi
case "$mode" in
    version) printf '%s\n' "${tag#v}"; exit 0 ;;
    app) set -- -c release ;;
    dmg|release)
        if [ "$mode" = release ]; then
            : "${DEVELOPER_ID:?请指定 Developer ID Application 证书全名}"
            : "${NOTARY_PROFILE:?请指定钥匙串中的公证凭据名称}"
            if ! security find-identity -v -p codesigning | grep -F 'Developer ID Application:' | grep -Fq "\"$DEVELOPER_ID\""; then
                printf '%s\n' '未找到指定的 Developer ID Application 证书和私钥。' >&2
                exit 1
            fi
        fi
        set -- -c release --scratch-path .build/universal --arch arm64 --arch x86_64 -Xswiftc -DSORA_DISTRIBUTION
        ;;
    *) printf '%s\n' '用法：sh macos/build-app.sh [version|app|dmg|release]' >&2; exit 2 ;;
esac

PATH="$PATH:$PWD/.build/tools"
if ! encoder=$(command -v cwebp); then
    printf '%s\n' '打包高清人物图需要 cwebp。请安装 WebP 工具（brew install webp），或将 cwebp 放到 macos/.build/tools/。' >&2
    exit 1
fi

swift build "$@"
binary="$(swift build "$@" --show-bin-path)/SoraPointer"
work=$(mktemp -d "$PWD/.build/package.XXXXXX")
trap 'rm -rf "$work"' EXIT
trap 'exit 1' HUP INT TERM
stage="$work/volume"
app="$stage/SoraPointer.app"
contents="$app/Contents"
assets="$contents/Resources"
mkdir -p "$contents/MacOS" "$assets/motion/frames" "$assets/motion/portraits" \
    "$assets/static/layers/portraits" "$assets/static/layers/symbols" "$assets/tsundere/layers/portraits"
install -m 755 "$binary" "$contents/MacOS/SoraPointer"
cp ../LICENSE "$assets/LICENSE"
cp ../art/LICENSE.md "$assets/ART-LICENSE.md"
if [ "$mode" != app ]; then
    case "$(lipo -archs "$contents/MacOS/SoraPointer")" in
        "arm64 x86_64"|"x86_64 arm64") ;;
        *) printf '%s\n' '安装包必须包含 arm64 和 x86_64 两种架构。' >&2; exit 1 ;;
    esac
fi
MACOSX_DEPLOYMENT_TARGET=14.0 xcrun swiftc -O -whole-module-optimization \
    Sources/SoraPointer/Cursor.swift Sources/SoraPointer/PortraitLayout.swift PackAssets.swift -o "$work/pack-assets"
"$work/pack-assets" "$assets" "$encoder"
for source in ../art/static/layers/symbols/*.png; do
    layer=${source#../art/static/}
    if grep -Fq "\"$layer\"" "$assets/static/cursors.json"; then
        cp "$source" "$assets/static/$layer"
    fi
done
for size in 32 48 64 96; do
    mkdir -p "$assets/static/png/$size" "$assets/tsundere/png/$size"
    cp "../art/tsundere/png/$size/default.png" "$assets/tsundere/png/$size/"
    cp "../art/static/png/$size/"*.png "$assets/static/png/$size/"
done

icons="$work/SoraPointer.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" ../art/portraits/peek.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" ../art/portraits/peek.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$assets/SoraPointer.icns"

plist="$contents/Info.plist"
plutil -create xml1 "$plist"
plutil -insert CFBundleIdentifier -string "$identifier" "$plist"
plutil -insert CFBundleExecutable -string SoraPointer "$plist"
plutil -insert CFBundleName -string SoraPointer "$plist"
plutil -insert CFBundleDisplayName -string "穹指针" "$plist"
plutil -insert CFBundlePackageType -string APPL "$plist"
plutil -insert CFBundleIconFile -string SoraPointer.icns "$plist"
plutil -insert CFBundleShortVersionString -string "$version" "$plist"
plutil -insert CFBundleVersion -string "$build" "$plist"
plutil -insert LSUIElement -bool true "$plist"
plutil -insert LSMinimumSystemVersion -string 14.0 "$plist"
if [ "$mode" = release ]; then
    codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$app"
else
    codesign --force --options runtime --sign - "$app"
fi
codesign --verify --deep --strict --all-architectures "$app"
"$contents/MacOS/SoraPointer" check-assets

if [ "$mode" = app ]; then
    output="$PWD/.build/SoraPointer.app"
    if [ -e "$output" ]; then mv "$output" "$work/previous.app"; fi
    if ! mv "$app" "$output"; then
        if [ -e "$work/previous.app" ]; then mv "$work/previous.app" "$output"; fi
        exit 1
    fi
    printf '%s\n' "$output"
    exit 0
fi

name="SoraPointer-${tag#v}-universal"
if [ "$mode" = dmg ]; then name="$name-local"; fi
image="$work/$name.dmg"
ln -s /Applications "$stage/Applications"
if diskutil image create from --help >/dev/null 2>&1; then
    diskutil image create from --format UDZO --volumeName "穹指针" "$stage" "$image"
else
    hdiutil create -format UDZO -volname "穹指针" -srcfolder "$stage" "$image"
fi
hdiutil verify -quiet "$image"
if [ "$mode" = release ]; then
    codesign --timestamp --sign "$DEVELOPER_ID" --identifier "$identifier.dmg" "$image"
    codesign --verify --strict "$image"
    if ! xcrun notarytool submit "$image" --keychain-profile "$NOTARY_PROFILE" --wait \
        --output-format plist --no-progress > "$work/result.plist"; then
        cat "$work/result.plist" >&2
        exit 1
    fi
    plutil -p "$work/result.plist"
    test "$(plutil -extract status raw "$work/result.plist")" = Accepted
    xcrun stapler staple "$image"
    xcrun stapler validate "$image"
    spctl --assess --type open --context context:primary-signature "$image"
fi
(cd "$work" && shasum -a 256 "$name.dmg" > "$name.dmg.sha256")
mv "$image" "$image.sha256" "$PWD/.build/"
printf '%s\n' "$PWD/.build/$name.dmg" "$PWD/.build/$name.dmg.sha256"
