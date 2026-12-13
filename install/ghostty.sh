#!/usr/bin/env bash
# Builds a Ghostty release from source and installs it into ~/.local.
#
#   install/ghostty.sh            install or update to the latest stable release
#   install/ghostty.sh 1.4.0      explicitly build a particular release
#
# Each release's Zig requirement comes from its source, not the global Zig.
set -euo pipefail

VERSION=${1:-}
if [[ -z $VERSION ]]; then
    VERSION=$(git ls-remote --tags --refs https://github.com/ghostty-org/ghostty.git |
        awk -F/ '$NF ~ /^v[0-9]+\.[0-9]+\.[0-9]+$/ {print substr($NF, 2)}' |
        sort -V | tail -1)
    [[ -n $VERSION ]] || { echo "No stable Ghostty release found" >&2; exit 1; }
    if [[ -x $HOME/.local/bin/ghostty ]]; then
        installed=$("$HOME/.local/bin/ghostty" +version | awk 'NR == 1 {print $2}')
        if dpkg --compare-versions "$installed" ge "$VERSION"; then
            echo "Ghostty $installed is current."
            exit 0
        fi
    fi
fi

prefix="$HOME/.local"
source_dir="$HOME/.local/src/ghostty-$VERSION"
tarball="$HOME/.cache/ghostty/ghostty-$VERSION.tar.gz"
# Ghostty's release signing key, from https://ghostty.org/docs/install/build
signing_key="RWQlAjJC23149WL2sEpT/l0QKy7hMIFhYdQOFy0Z7z7PbneUgvlsnYcV"

# From https://ghostty.org/docs/install/build (Debian and Ubuntu), plus:
packages=(
    gettext libadwaita-1-dev libgtk-4-dev libxml2-utils pkg-config
    libegl-dev # Ghostty 1.4 renders through EGL
    minisign   # checks the source tarball signature
    patchelf   # see the rpath step below
)
missing=()
for package in "${packages[@]}"; do
    [ "$(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null)" = installed ] ||
        missing+=("$package")
done
if ((${#missing[@]})); then
    sudo apt-get update
    sudo apt-get install -y "${missing[@]}"
fi

if [ ! -f "$source_dir/build.zig" ]; then
    mkdir -p -- "$(dirname -- "$tarball")" "$source_dir"
    url="https://release.files.ghostty.org/$VERSION/ghostty-$VERSION.tar.gz"
    curl -fL --progress-bar -o "$tarball" "$url"
    curl -fsSL -o "$tarball.minisig" "$url.minisig"
    minisign -V -q -m "$tarball" -P "$signing_key"
    tar -xzf "$tarball" -C "$source_dir" --strip-components=1
fi

zig_version="$(sed -n 's/.*\.minimum_zig_version = "\(.*\)".*/\1/p' "$source_dir/build.zig.zon")"
[ -n "$zig_version" ] || { echo "No Zig version found in $source_dir/build.zig.zon" >&2; exit 1; }

# Ubuntu does not package gtk4-layer-shell, so -fno-sys builds the bundled
# copy. The version string is explicit because a tarball has no git history.
cd -- "$source_dir"
mise exec "zig@$zig_version" -- zig build -p "$prefix" \
    -Doptimize=ReleaseFast \
    -fno-sys=gtk4-layer-shell \
    "-Dversion-string=$VERSION"

# Let the binary find that bundled library in ~/.local/lib.
rpath="$(patchelf --print-rpath "$prefix/bin/ghostty")"
case ":$rpath:" in
    *":\$ORIGIN/../lib:"*) ;;
    *) patchelf --set-rpath "\$ORIGIN/../lib${rpath:+:$rpath}" "$prefix/bin/ghostty" ;;
esac

# The desktop, D-Bus and systemd files call a bare `ghostty`, which those
# launchers cannot find in ~/.local/bin. Point them at the installed binary.
sed -i -E "s#^(ExecStart|Exec|TryExec)=ghostty( |\$)#\\1=$prefix/bin/ghostty\\2#" \
    "$prefix/share/applications/com.mitchellh.ghostty.desktop" \
    "$prefix/share/dbus-1/services/com.mitchellh.ghostty.service" \
    "$prefix/share/systemd/user/app-com.mitchellh.ghostty.service"
systemctl --user daemon-reload 2>/dev/null || true

"$prefix/bin/ghostty" --version
