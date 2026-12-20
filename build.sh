#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="thOnk_0+2.app"
options=(-arch arm64 -arch x86_64)
if [[ ${1-} == preview ]]; then app="Preview.app";options=(-arch arm64 -DSNAPSHOT);fi
if [[ ${1-} == test ]]; then app="Integration.app";options=(-arch arm64 -DINTEGRATION);fi
dest="$app/Contents"
mkdir -p "$dest/MacOS" "$dest/Resources"
cp Info.plist "$dest/"
cp art/* "$dest/Resources/"
/usr/bin/clang++ -std=c++17 -fobjc-arc -O3 -mmacosx-version-min=11.0 "${options[@]}" Main.mm -framework AVFoundation -framework Cocoa -framework AudioToolbox -o "$dest/MacOS/thOnk"
codesign --force --sign - "$app"
codesign --verify --strict --all-architectures "$app"
file "$dest/MacOS/thOnk"
