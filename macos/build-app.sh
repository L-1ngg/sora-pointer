#!/bin/sh
set -eu
cd "$(dirname "$0")"

swift build -c release
binary="$(swift build -c release --show-bin-path)/SoraPointer"
app="$PWD/.build/SoraPointer.app"
contents="$app/Contents"
assets="$contents/Resources"
mkdir -p "$contents/MacOS" "$assets/motion/frames" "$assets/motion/portraits" \
    "$assets/static/layers/portraits" "$assets/static/layers/symbols" "$assets/tsundere/layers/portraits"
install -m 755 "$binary" "$contents/MacOS/SoraPointer"
cp ../art/static/cursors.json "$assets/static/"
cp ../art/motion/motion.json "$assets/motion/"
cp ../art/motion/frames/*.webp "$assets/motion/frames/"
cp ../art/motion/portraits/*.webp "$assets/motion/portraits/"
for source in ../art/static/layers/*/*.png; do
    layer=${source#../art/static/}
    if grep -Fq "\"$layer\"" "$assets/static/cursors.json"; then
        cp "$source" "$assets/static/$layer"
    fi
done
cp ../art/tsundere/layers/portraits/peek.png "$assets/tsundere/layers/portraits/"
for size in 32 48 64 96; do
    mkdir -p "$assets/static/png/$size" "$assets/tsundere/png/$size"
    cp "../art/tsundere/png/$size/default.png" "$assets/tsundere/png/$size/"
    cp "../art/static/png/$size/"*.png "$assets/static/png/$size/"
done

plist="$contents/Info.plist"
plutil -create xml1 "$plist"
plutil -insert CFBundleIdentifier -string local.SoraPointer.Trial "$plist"
plutil -insert CFBundleExecutable -string SoraPointer "$plist"
plutil -insert CFBundleName -string SoraPointer "$plist"
plutil -insert CFBundleDisplayName -string "穹指针" "$plist"
plutil -insert CFBundlePackageType -string APPL "$plist"
plutil -insert CFBundleVersion -string 3 "$plist"
plutil -insert LSUIElement -bool true "$plist"
plutil -insert LSMinimumSystemVersion -string 14.0 "$plist"
codesign --force --sign - "$app"
printf '%s\n' "$app"
