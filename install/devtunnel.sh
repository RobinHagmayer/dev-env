#!/usr/bin/env bash
# Installs Microsoft Dev Tunnels, or updates it to the latest release.
#
#   install/devtunnel.sh
#
# Microsoft's own installer writes to ~/bin and edits shell startup files, so
# this downloads the binary directly. Needs the libsecret-1-0 apt package.
set -euo pipefail

dir="$HOME/.local/opt/devtunnel"
launcher="$HOME/.local/bin/devtunnel"

mkdir -p -- "$dir" "$(dirname -- "$launcher")"
curl -fL --progress-bar -o "$dir/devtunnel.new" https://aka.ms/TunnelsCliDownload/linux-x64
chmod +x "$dir/devtunnel.new"
mv -- "$dir/devtunnel.new" "$dir/devtunnel"

# The CLI is a self-extracting .NET bundle. Keep what it unpacks in the cache
# instead of ~/.net, without changing that for every other .NET program.
cat >"$launcher" <<'EOF'
#!/bin/sh
export DOTNET_BUNDLE_EXTRACT_BASE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/devtunnel/dotnet"
exec "$HOME/.local/opt/devtunnel/devtunnel" "$@"
EOF
chmod +x "$launcher"

"$launcher" --version
