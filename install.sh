#!/bin/bash
# Installs ThermoPeek in /Applications (or ~/Applications) and opens it. Run it again to update.
#   curl -fsSL https://raw.githubusercontent.com/PhamTienThanhCong/ThermoPeek/main/install.sh | bash
#
# In a copy of the source:
#   ./install.sh --from-source     build it here instead of downloading; needs Apple's Command Line Tools
#   ./install.sh --no-launch       install without opening it
#   INSTALL_DIR=<folder>           install somewhere else
#   THERMOPEEK_ZIP=<url>           download another build
set -euo pipefail

bundle_id=io.github.thermopeek.ThermoPeek
zip_url=${THERMOPEEK_ZIP:-https://github.com/PhamTienThanhCong/ThermoPeek/releases/latest/download/ThermoPeek.zip}
stage=
dest=

fail() { echo "error: $*" >&2; exit 1; }
exists() { [[ -e "$dest" || -L "$dest" ]]; }
id_of() { plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2>/dev/null || echo "no bundle id"; }

# If anything goes wrong while the apps are being swapped, the old one goes back.
cleanup() {
    [[ -n "$stage" ]] || return 0
    if [[ -e "$stage/old.app" ]] && ! exists && ! mv "$stage/old.app" "$dest"; then
        echo "error: could not put the previous app back. It is here: $stage/old.app" >&2
        return 0
    fi
    rm -rf "$stage"
}

# ThermoPeek allows one running copy. Before opening the new one, every copy of this user has to quit,
# wherever it runs from. With --no-launch only the copy being replaced matters.
running() {
    ps -xo pid=,comm= | awk -v exe="$dest/Contents/MacOS/ThermoPeek" -v any="$1" '
        { pid = $1; sub(/^ *[0-9]+ /, ""); if ($0 == exe || (any && $0 ~ /(^|\/)ThermoPeek$/)) print pid }'
}

# In a function, so that a download of this script that breaks off halfway does nothing.
main() {
    local launch=1 source=0 dir pids
    for option in "$@"; do
        case "$option" in
            --no-launch) launch=0 ;;
            --from-source) source=1 ;;
            *) fail "unknown option $option (there are --from-source and --no-launch)" ;;
        esac
    done
    (( $(sw_vers -productVersion | cut -d. -f1) >= 14 )) || fail "ThermoPeek needs macOS 14 or later. / ThermoPeek cần macOS 14 trở lên."

    if [[ -n "${INSTALL_DIR:-}" ]]; then dir=$INSTALL_DIR
    elif [[ -w /Applications ]]; then dir=/Applications
    else dir=$HOME/Applications
    fi
    mkdir -p "$dir"
    dir="$(cd "$dir" && pwd -P)"
    dest=$dir/ThermoPeek.app
    if exists && [[ "$(id_of "$dest")" != "$bundle_id" ]]; then
        fail "$dest is a different app ($(id_of "$dest")). Move it away and run this again."
    fi

    # Next to the destination, so the swap is a rename and a failed copy leaves the installed app untouched.
    trap cleanup EXIT
    trap 'exit 1' INT TERM HUP
    stage="$(mktemp -d "$dir/.thermopeek-install.XXXXXX")"
    if (( source )); then
        cd "$(dirname "${BASH_SOURCE[0]:-.}")"
        [[ -f scripts/build-app.sh ]] || fail "--from-source only works in a copy of the source"
        bash scripts/build-app.sh --native
        ditto dist/ThermoPeek.app "$stage/new.app"
    else
        echo "Downloading ThermoPeek... / Đang tải ThermoPeek..."
        curl -fL --retry 3 --connect-timeout 15 --progress-bar "$zip_url" -o "$stage/ThermoPeek.zip" || fail "the download failed. / Tải không được, kiểm tra mạng rồi thử lại."
        ditto -x -k "$stage/ThermoPeek.zip" "$stage/unzipped" || fail "the download is damaged. / File tải về bị hỏng, hãy thử lại."
        mv "$stage/unzipped/ThermoPeek.app" "$stage/new.app"
    fi
    codesign --verify --strict "$stage/new.app" || fail "the new app is damaged"
    [[ "$(id_of "$stage/new.app")" == "$bundle_id" ]] || fail "the new app is not ThermoPeek"

    pids="$(running "$launch")"
    if [[ -n "$pids" ]]; then
        echo "Quitting the running copy..."
        # Unquoted on purpose: one argument per process.
        kill $pids 2>/dev/null || true
        for _ in {1..50}; do [[ -z "$(running "$launch")" ]] && break; sleep 0.1; done
        [[ -z "$(running "$launch")" ]] || fail "ThermoPeek is still running. Quit it from its menu, then run this again."
    fi

    if exists; then mv "$dest" "$stage/old.app"; fi
    mv "$stage/new.app" "$dest" || fail "could not write to $dir"
    echo "Installed $dest / Đã cài xong"
    if (( launch )); then open "$dest"; fi
}

main "$@"
