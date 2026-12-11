#!/usr/bin/env bash
# Sets up this dev environment on Ubuntu. Safe to rerun: every step skips what
# is already there, and sudo is only asked for when something is missing.
#
#   ./bootstrap.sh
#
# Nothing here pins a version. Updates afterwards: see README.md.
set -euo pipefail

repo="$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")" && pwd)"
cd -- "$repo"

APT_PACKAGES=(
    # general tools
    btop ca-certificates curl fzf git jq ripgrep stow tmux tree unzip wget xz-utils
    build-essential    # C linker for Rust and native Node modules
    fontconfig         # fc-cache for the Nerd Font
    language-pack-de   # de_DE.UTF-8 for the locale package
    libsecret-1-0      # devtunnel credential storage
    podman uidmap      # rootless containers
    # from the extra repositories added below, updated by `apt upgrade`
    fish gh google-cloud-cli
)

# Stow packages. Folded ones link the whole directory, the others link file by
# file so that tools can keep their own untracked files next to them.
STOW_FOLDED=(git nvim nvim-legacy)
STOW_UNFOLDED=(agents bash fish ghostty locale mise pi pnpm shell t3code uv)

step() { printf '\n==> %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
apt_repo_known() { grep -rqsF -- "$1" /etc/apt/sources.list /etc/apt/sources.list.d; }
apt_installed() { [ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null)" = installed ]; }

step "apt repositories"
if ! apt_repo_known cli.github.com/packages; then
    sudo install -d -m 0755 /etc/apt/keyrings
    curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg |
        sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null
    sudo tee /etc/apt/sources.list.d/github-cli.sources >/dev/null <<EOF
Types: deb
URIs: https://cli.github.com/packages
Suites: stable
Components: main
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/githubcli-archive-keyring.gpg
EOF
fi
if ! apt_repo_known packages.cloud.google.com/apt; then
    sudo install -d -m 0755 /etc/apt/keyrings
    curl -fsSL https://packages.cloud.google.com/apt/doc/apt-key.gpg |
        sudo tee /etc/apt/keyrings/google-cloud.asc >/dev/null
    sudo tee /etc/apt/sources.list.d/google-cloud-cli.sources >/dev/null <<EOF
Types: deb
URIs: https://packages.cloud.google.com/apt
Suites: cloud-sdk
Components: main
Signed-By: /etc/apt/keyrings/google-cloud.asc
EOF
fi
if ! apt_repo_known fish-shell/release-4; then
    apt_installed software-properties-common ||
        { sudo apt-get update && sudo apt-get install -y software-properties-common; }
    sudo add-apt-repository -y --no-update ppa:fish-shell/release-4
fi

step "apt packages"
missing=()
for package in "${APT_PACKAGES[@]}"; do
    apt_installed "$package" || missing+=("$package")
done
if ((${#missing[@]})); then
    sudo apt-get update
    sudo apt-get install -y "${missing[@]}"
fi

step "dotfiles (stow)"
# Ubuntu creates these from /etc/skel; stow will not replace real files.
for file in .bashrc .profile; do
    if [ -e "$HOME/$file" ] && [ ! -L "$HOME/$file" ]; then
        mv -v -- "$HOME/$file" "$HOME/$file.before-dotfiles"
    fi
done
conflicts=()
for package in "${STOW_FOLDED[@]}"; do
    stow --target="$HOME" "$package" || conflicts+=("$package")
done
for package in "${STOW_UNFOLDED[@]}"; do
    stow --target="$HOME" --no-folding "$package" || conflicts+=("$package")
done
if ((${#conflicts[@]})); then
    echo "Not linked because real files are in the way: ${conflicts[*]}"
    echo "Inspect with: stow --simulate --verbose <package>"
fi

# PATH and tool variables for the rest of this script.
# shellcheck source=shell/.config/shell/env.sh
. "$HOME/.config/shell/env.sh"

step "mise and the tools in mise/.config/mise/config.toml"
have mise || curl -fsSL https://mise.run | MISE_INSTALL_HELP=0 sh
mise install

step "AI coding tools (each one updates itself afterwards)"
have claude || curl -fsSL https://claude.ai/install.sh | bash
have codex || curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=1 sh
have pi || curl -fsSL https://pi.dev/install.sh | sh

step "Meslo Nerd Font"
font_dir="$HOME/.local/share/fonts/Meslo"
if [ ! -d "$font_dir" ]; then
    mkdir -p -- "$font_dir"
    curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/Meslo.tar.xz |
        tar -xJ -C "$font_dir"
    fc-cache --force "$font_dir"
fi

step "small extras"
# Scripts and tools that call `docker` get Podman.
mkdir -p -- "$HOME/.local/bin"
[ -e "$HOME/.local/bin/docker" ] || ln -s /usr/bin/podman "$HOME/.local/bin/docker"
if gh extension list 2>/dev/null | grep -q '^gh stack'; then
    :
elif gh auth status >/dev/null 2>&1; then
    gh extension install github/gh-stack
else
    echo "gh is not logged in: run 'gh auth login', then rerun to get the gh stack extension."
fi

step "tools with their own install script"
have devtunnel || "$repo/install/devtunnel.sh"
have ghostty || "$repo/install/ghostty.sh"

step "done"
echo "Log out and back in once, so the desktop session picks up the new environment."
