#!/bin/bash
# Builds dist/ThermoPeek.app from source.
#   scripts/build-app.sh            for Apple silicon and Intel, plus dist/ThermoPeek.zip and .dmg to share
#   scripts/build-app.sh --native   for this Mac only: faster, nothing to share
set -euo pipefail
cd "$(dirname "$0")/.."

fail() { echo "error: $*" >&2; exit 1; }

case "${1:-}" in
    "") archs=(arm64 x86_64) ;;
    --native) archs=("$(uname -m)") ;;
    *) fail "unknown option $1 (the only option is --native)" ;;
esac

version="$(tr -d '[:space:]' < VERSION)"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "VERSION must look like 1.2.3, got '$version'"
# /usr/bin/swift exists even without Apple's tools, so ask where the real one is.
if ! found="$(xcrun --find swift 2>&1)"; then
    echo "$found" >&2
    fail "Apple's developer tools are not ready.
Run this, click Install in the window that appears, wait until it has finished, then try again:

    xcode-select --install

Máy chưa có công cụ của Apple. Chạy lệnh trên, bấm Cài đặt trong cửa sổ hiện ra, đợi cài xong rồi thử lại."
fi

app=dist/ThermoPeek.app
zip=dist/ThermoPeek.zip
dmg=dist/ThermoPeek.dmg
work=.build-app
binary=$app/Contents/MacOS/ThermoPeek

# Removed first, so a failed build never leaves an old app that looks new.
rm -rf "$app" "$zip" "$dmg"
mkdir -p "$work" "$app/Contents/MacOS" "$app/Contents/Resources"

# One `swift build --arch arm64 --arch x86_64` needs full Xcode. Separate builds do not, and they
# can run at the same time because each has its own scratch folder.
echo "Building ThermoPeek $version for ${archs[*]} (the first build takes a minute or two)..."
pids=()
trap 'kill "${pids[@]}" 2>/dev/null || true' INT TERM
for arch in "${archs[@]}"; do
    swift build -c release --product ThermoPeek --triple "$arch-apple-macosx14.0" \
        --scratch-path "$work/$arch" > "$work/$arch.log" 2>&1 &
    pids+=($!)
done
failed=()
for i in "${!archs[@]}"; do
    wait "${pids[$i]}" || failed+=("${archs[$i]}")
done
trap - INT TERM
if (( ${#failed[@]} )); then
    rm -rf "$app"
    for arch in "${failed[@]}"; do
        echo "----- $arch build output -----" >&2
        cat "$work/$arch.log" >&2
    done
    fail "the build failed for: ${failed[*]}"
fi

for arch in "${archs[@]}"; do grep "warning: " "$work/$arch.log" || true; done

slices=()
for arch in "${archs[@]}"; do slices+=("$work/$arch/$arch-apple-macosx/release/ThermoPeek"); done
lipo -create "${slices[@]}" -output "$binary"
lipo "$binary" -verify_arch "${archs[@]}" || fail "the app is missing one of: ${archs[*]}"
# Debug symbols hold full paths from this computer, so they stay out of an app that gets shared.
strip -S "$binary"

cp Resources/AppIcon.icns "$app/Contents/Resources/"
plist=$app/Contents/Info.plist
cp Resources/Info.plist "$plist"
plutil -insert CFBundleShortVersionString -string "$version" "$plist"
plutil -insert CFBundleVersion -string "$version" "$plist"
plutil -lint "$plist"

# Finder and iCloud can tag files with attributes that codesign rejects.
xattr -cr "$app"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
echo "Built $app ($(lipo -archs "$binary"))"

if [[ "${1:-}" != --native ]]; then
    ditto -c -k --norsrc --keepParent "$app" "$zip"
    echo "Built $zip"

    # Opens as a window with the app next to a shortcut to Applications.
    rm -rf "$work/dmg"
    mkdir "$work/dmg"
    ditto "$app" "$work/dmg/ThermoPeek.app"
    ln -s /Applications "$work/dmg/Applications"
    # hdiutil sometimes reports "Resource busy" while Spotlight looks at the new disk.
    for attempt in 1 2 3; do
        hdiutil create -quiet -ov -volname ThermoPeek -srcfolder "$work/dmg" -format UDZO "$dmg" && break
        (( attempt < 3 )) || fail "could not create $dmg"
        sleep 2
    done
    echo "Built $dmg"
fi
