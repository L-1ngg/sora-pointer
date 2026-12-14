#!/bin/sh
set -eu
cd "$(dirname "$0")"

swift build -c release
binary="$(swift build -c release --show-bin-path)/SoraPointer"
app="$PWD/.build/SoraPointer.app"
contents="$app/Contents"
assets="$contents/Resources/static"
mkdir -p "$contents/MacOS" "$assets"
install -m 755 "$binary" "$contents/MacOS/SoraPointer"
cp ../art/static/cursors.json "$assets/"
for size in 32 48 64 96; do
    mkdir -p "$assets/png/$size"
    for name in default pointer text wait; do
        cp "../art/static/png/$size/$name.png" "$assets/png/$size/"
    done
done

plist="$contents/Info.plist"
plutil -create xml1 "$plist"
plutil -insert CFBundleIdentifier -string local.SoraPointer.Trial "$plist"
plutil -insert CFBundleExecutable -string SoraPointer "$plist"
plutil -insert CFBundleName -string SoraPointer "$plist"
plutil -insert CFBundleDisplayName -string "穹指针" "$plist"
plutil -insert CFBundlePackageType -string APPL "$plist"
plutil -insert CFBundleVersion -string 1 "$plist"
plutil -insert LSMinimumSystemVersion -string 14.0 "$plist"
codesign --force --sign - "$app"
printf '%s\n' "$app"
