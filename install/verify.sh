#!/usr/bin/env bash
# Check the executables the shell actually selects, not just mise's inventory.
set -euo pipefail

echo "==> Verify mise tools"
shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
failed=0
for cmd in node npm pnpm go rustc cargo zig uv pulumi nvim tree-sitter ghq; do
    path=$(command -v "$cmd" || true)
    if [[ $path != "$shims/$cmd" ]]; then
        echo "$cmd: expected $shims/$cmd, found ${path:-nothing}" >&2
        failed=1
    elif [[ ! -x $(mise which "$cmd") ]]; then
        echo "$cmd: mise could not resolve an executable" >&2
        failed=1
    fi
done
if ((failed)); then exit 1; fi
echo "All expected mise commands resolve through shims."
