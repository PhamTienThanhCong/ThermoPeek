#!/bin/bash
# Builds ThermoPeek for this Mac, puts it in /Applications (or ~/Applications) and opens it.
#   scripts/install.sh --no-launch            install without opening it
#   INSTALL_DIR=<folder> scripts/install.sh   install somewhere else
set -euo pipefail

bundle_id=io.github.thermopeek.ThermoPeek
fail() { echo "error: $*" >&2; exit 1; }

launch=1
case "${1:-}" in
    "") ;;
    --no-launch) launch=0 ;;
    *) fail "unknown option $1 (the only option is --no-launch)" ;;
esac

if [[ -n "${INSTALL_DIR:-}" ]]; then dir=$INSTALL_DIR
elif [[ -w /Applications ]]; then dir=/Applications
else dir=$HOME/Applications
fi
mkdir -p "$dir"
dir="$(cd "$dir" && pwd -P)"
dest=$dir/ThermoPeek.app

exists() { [[ -e "$dest" || -L "$dest" ]]; }
if exists; then
    found="$(plutil -extract CFBundleIdentifier raw "$dest/Contents/Info.plist" 2>/dev/null)" || found="no bundle id"
    [[ "$found" == "$bundle_id" ]] || fail "$dest is a different app ($found). Move it away and run this again."
fi

cd "$(dirname "$0")/.."
bash scripts/build-app.sh --native

# Copy next to the destination first, so a failed copy leaves the installed app untouched.
stage="$(mktemp -d "$dir/.thermopeek-install.XXXXXX")"
# Runs however the script ends, Ctrl-C included. The previous app waits in $stage during the swap, so
# $stage may only be deleted once an app is back in place.
cleanup() {
    trap '' INT TERM HUP
    if [[ -e "$stage/old.app" ]] && ! exists && ! mv "$stage/old.app" "$dest"; then
        echo "error: your previous ThermoPeek could not be put back. It is safe here, move it yourself:" >&2
        echo "    $stage/old.app" >&2
        return
    fi
    rm -rf "$stage"
}
trap cleanup EXIT
ditto dist/ThermoPeek.app "$stage/new.app"
codesign --verify --strict "$stage/new.app"

# ThermoPeek allows one running copy. Before opening the new one, every copy of this user has to quit,
# wherever it runs from. With --no-launch only the copy being replaced matters.
running() {
    ps -xo pid=,comm= | awk -v exe="$dest/Contents/MacOS/ThermoPeek" -v any="$launch" '
        { pid = $1; sub(/^ *[0-9]+ /, ""); if ($0 == exe || (any && $0 ~ /(^|\/)ThermoPeek$/)) print pid }'
}
pids="$(running)"
if [[ -n "$pids" ]]; then
    echo "Quitting the running copy..."
    # Unquoted on purpose: one argument per process.
    kill $pids 2>/dev/null || true
    for _ in {1..50}; do [[ -z "$(running)" ]] && break; sleep 0.1; done
    [[ -z "$(running)" ]] || fail "ThermoPeek is still running. Quit it from its menu, then run this again."
fi

if exists; then mv "$dest" "$stage/old.app"; fi
mv "$stage/new.app" "$dest" || fail "could not write to $dir"
echo "Installed $dest"
if (( launch )); then open "$dest"; fi
