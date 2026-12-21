#!/usr/bin/env bash
# Builds the Ghostty terminal from the signed release tarball and installs it into ~/.local.
# The Ubuntu archive is often a release behind (26.04 ships 1.3.0, which loses tmux mouse clicks).
#
# Usage: ./install-ghostty.sh [version]   (default: GHOSTTY_VERSION below)
#
# - Needs GTK 4.18+ and libadwaita 1.7+ (Ubuntu 26.04 or newer), the build dependencies come from apt.
# - Every Ghostty release needs one specific Zig version (minimum_zig_version in build.zig.zon). That
#   Zig is downloaded into ~/tools, checked against the checksum on ziglang.org.
# - The tarball is checked with minisign against the Ghostty release key.
# - Installs into ~/.local (bin, share/applications, share/terminfo, ...): no sudo needed for the
#   install itself, and ~/.local/bin comes first in PATH (see home/.profile). The desktop file and
#   the services get the full path of the binary, so the app launcher finds it without that PATH.
# Running it again with the version that is already installed does nothing.

set -euo pipefail

GHOSTTY_VERSION="${1:-1.4.0}"
# Public key of the Ghostty releases, from https://ghostty.org/docs/install/build
GHOSTTY_MINISIGN_KEY="RWQlAjJC23149WL2sEpT/l0QKy7hMIFhYdQOFy0Z7z7PbneUgvlsnYcV"
TOOLS_DIR="$HOME/tools"
PREFIX="$HOME/.local"
BUILD_PACKAGES=(curl xz-utils python3 pkg-config minisign
    libgtk-4-dev libgtk4-layer-shell-dev libadwaita-1-dev gettext libxml2-utils)

log() {
    printf '\n\033[1;34m==> %s\033[0m\n' "$*"
}

warn() {
    printf '\033[1;33mwarning: %s\033[0m\n' "$*" >&2
}

die() {
    printf '\033[1;31merror: %s\033[0m\n' "$*" >&2
    exit 1
}

installed_version() {
    if [[ -x "$PREFIX/bin/ghostty" ]]; then
        "$PREFIX/bin/ghostty" --version 2>/dev/null | sed -n 's/^Ghostty \([^ ]*\).*/\1/p' | head -1
    fi
}

install_build_packages() {
    log "build dependencies (apt)"
    sudo apt-get update
    sudo apt-get install -y "${BUILD_PACKAGES[@]}"

    if ! pkg-config --atleast-version=4.18 gtk4; then
        die "Ghostty needs GTK 4.18+, this system has $(pkg-config --modversion gtk4) (Ubuntu 26.04 or newer is needed)"
    fi
    if ! pkg-config --atleast-version=1.7 libadwaita-1; then
        die "Ghostty needs libadwaita 1.7+, this system has $(pkg-config --modversion libadwaita-1)"
    fi
}

# Downloads and checks the source tarball, then unpacks it into $1.
fetch_ghostty_source() {
    local source_dir="$1"
    local download_dir="$2"
    local tarball="ghostty-$GHOSTTY_VERSION.tar.gz"
    local url="https://release.files.ghostty.org/$GHOSTTY_VERSION/$tarball"

    log "ghostty $GHOSTTY_VERSION source"
    curl -fsSL -o "$download_dir/$tarball" "$url"
    curl -fsSL -o "$download_dir/$tarball.minisig" "$url.minisig"
    minisign -V -q -P "$GHOSTTY_MINISIGN_KEY" -m "$download_dir/$tarball" -x "$download_dir/$tarball.minisig" \
        || die "the signature of $tarball is not valid"

    rm -rf "$source_dir"
    mkdir -p "$source_dir"
    tar -xzf "$download_dir/$tarball" -C "$source_dir" --strip-components=1
}

# Prints the path of the zig binary for version $1, downloads it first when it is not in ~/tools.
ensure_zig() {
    local zig_version="$1"
    local download_dir="$2"
    local zig_arch
    case "$(uname -m)" in
        x86_64) zig_arch=x86_64 ;;
        aarch64 | arm64) zig_arch=aarch64 ;;
        *) die "no Zig release for $(uname -m)" ;;
    esac

    local zig_dir="$TOOLS_DIR/zig-$zig_version"
    if [[ -x "$zig_dir/zig" ]]; then
        echo "$zig_dir/zig"
        return
    fi

    log "zig $zig_version" >&2
    # The download index has the tarball URL and its sha256 for every release
    local index="$download_dir/zig-index.json"
    curl -fsSL -o "$index" https://ziglang.org/download/index.json
    local url shasum
    read -r url shasum < <(python3 -I -c '
import json, sys
release = json.load(open(sys.argv[1])).get(sys.argv[2], {}).get(sys.argv[3])
if release:
    print(release["tarball"], release["shasum"])
' "$index" "$zig_version" "$zig_arch-linux") || true
    if [[ -z "${url:-}" ]]; then
        die "Zig $zig_version for $zig_arch-linux is not on https://ziglang.org/download"
    fi

    local tarball="$download_dir/zig.tar.xz"
    curl -fsSL -o "$tarball" "$url"
    if ! sha256sum --check --quiet <<< "$shasum  $tarball" >&2; then
        die "the checksum of $url is not correct"
    fi

    mkdir -p "$TOOLS_DIR"
    rm -rf "$zig_dir"
    mkdir -p "$zig_dir"
    tar -xJf "$tarball" -C "$zig_dir" --strip-components=1
    echo "$zig_dir/zig"
}

warn_about_other_installs() {
    if dpkg-query -W -f='${Status}' ghostty 2>/dev/null | grep -q "install ok installed"; then
        warn "the apt package ghostty is also installed, remove it with: sudo apt remove ghostty"
    fi
    if command -v snap > /dev/null 2>&1 && snap list ghostty > /dev/null 2>&1; then
        warn "the ghostty snap is also installed, remove it with: sudo snap remove ghostty"
    fi
}

main() {
    if [[ "$(installed_version)" == "$GHOSTTY_VERSION" ]]; then
        echo "ghostty $GHOSTTY_VERSION is already installed in $PREFIX"
        warn_about_other_installs
        return
    fi

    install_build_packages

    local download_dir
    download_dir="$(mktemp -d)"
    # shellcheck disable=SC2064  # expand now: download_dir is local
    trap "rm -rf '$download_dir'" EXIT

    local source_dir="$TOOLS_DIR/ghostty-$GHOSTTY_VERSION"
    fetch_ghostty_source "$source_dir" "$download_dir"

    local zig_version zig
    zig_version="$(sed -n 's/.*\.minimum_zig_version = "\([^"]*\)".*/\1/p' "$source_dir/build.zig.zon")"
    if [[ -z "$zig_version" ]]; then
        die "could not read minimum_zig_version from $source_dir/build.zig.zon"
    fi
    zig="$(ensure_zig "$zig_version" "$download_dir")"

    log "building ghostty $GHOSTTY_VERSION with zig $zig_version, installing into $PREFIX"
    # -Dinstalled-exe-path: the desktop file, D-Bus and systemd services get the full path. Without
    # it they run plain `ghostty`: GNOME and systemd do not have ~/.local/bin in their PATH, so the
    # launcher hides Ghostty (TryExec) and starting it through D-Bus fails.
    # -Dversion-string: the tarball has no git data, without it the version shows as 1.4.0-dev.
    (cd "$source_dir" && "$zig" build -p "$PREFIX" -Doptimize=ReleaseFast \
        -Dinstalled-exe-path="$PREFIX/bin/ghostty" \
        -Dversion-string="$GHOSTTY_VERSION")
    # Load the new systemd user service, the old one can still name plain `ghostty`
    systemctl --user daemon-reload 2>/dev/null || true

    log "installed $("$PREFIX/bin/ghostty" --version | head -1)"
    warn_about_other_installs
    echo "close all Ghostty windows and start it again to use the new version"
}

main "$@"
