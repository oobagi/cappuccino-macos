#!/bin/bash
# Builds the app into .build. Pass --install to also copy it to ~/Applications and open it.
set -euo pipefail
cd "$(dirname "$0")"
plist() { /usr/libexec/PlistBuddy -c "Print $1" Info.plist; }
name=$(plist CFBundleName)
minimum=$(plist LSMinimumSystemVersion)
export MACOSX_DEPLOYMENT_TARGET=$minimum
mkdir -p .build
stage=$(mktemp -d .build/stage.XXXXXX)
trap 'rm -rf "$stage"' EXIT
app="$stage/$name.app"
bin="$app/Contents/MacOS"
mkdir -p "$bin" "$app/Contents/Resources" "$stage/$name.iconset"
swiftc -swift-version 5 Sources/Mark.swift Tools/main.swift -o "$stage/make-icon"
"$stage/make-icon" "$stage/$name.iconset"
iconutil -c icns "$stage/$name.iconset" -o "$app/Contents/Resources/$name.icns"
cp Info.plist "$app/Contents/"

read -ra archs <<< "${ARCHS:-$(uname -m)}"
slices=()
for arch in "${archs[@]}"; do
    target="$arch-apple-macosx$minimum"
    extra=()
    if [[ -f Sources/Audio.m ]]; then
        clang -target "$target" -O2 -fobjc-arc -c Sources/Audio.m -o "$stage/Audio-$arch.o"
        extra=(-import-objc-header Sources/Audio.h "$stage/Audio-$arch.o" -framework CoreAudio)
    fi
    swiftc -target "$target" -swift-version 5 -parse-as-library -Osize -whole-module-optimization \
        Sources/*.swift Sources/Shell/*.swift ${extra[@]+"${extra[@]}"} -o "$stage/$name-$arch"
    slices+=("$stage/$name-$arch")
done
lipo -create "${slices[@]}" -output "$bin/$name"
strip -x "$bin/$name"

# Builds a small program that ships inside the app: where it goes, then its sources.
tool() {
    local out=$1 slices=() arch
    shift
    for arch in "${archs[@]}"; do
        swiftc -target "$arch-apple-macosx$minimum" -swift-version 5 -Osize -whole-module-optimization "$@" -o "$stage/tool-$arch"
        slices+=("$stage/tool-$arch")
    done
    lipo -create "${slices[@]}" -output "$out"
    strip -x "$out"
}
if [[ -d Helper ]]; then
    tool "$bin/${name}Lid" Helper/*.swift Sources/LidService.swift
    label=$(/usr/libexec/PlistBuddy -c "Print Label" Helper/launchd.plist)
    mkdir -p "$app/Contents/Library/LaunchDaemons"
    cp Helper/launchd.plist "$app/Contents/Library/LaunchDaemons/$label.plist"
fi
if [[ -d CLI ]]; then
    # In its own folder, so that folder can go in PATH, and because Macs don't tell its name apart from the app's.
    command="$app/Contents/Helpers/$(tr '[:upper:]' '[:lower:]' <<< "$name")"
    mkdir -p "$app/Contents/Helpers"
    tool "$command" CLI/*.swift Sources/Command.swift Sources/Time.swift
fi

sign=(codesign --force --sign "${SIGN_IDENTITY:--}")
if [[ -n "${SIGN_IDENTITY:-}" ]]; then sign+=(--options runtime --timestamp); fi
if [[ -d Helper ]]; then "${sign[@]}" --identifier "$label" "$bin/${name}Lid"; fi
if [[ -d CLI ]]; then "${sign[@]}" "$command"; fi
"${sign[@]}" "$app"
rm -rf ".build/$name.app"
mv "$app" ".build/$name.app"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x "$name" || true
    mkdir -p ~/Applications
    rm -rf ~/Applications/"$name.app"
    ditto ".build/$name.app" ~/Applications/"$name.app"
    open ~/Applications/"$name.app"
fi
