#!/usr/bin/env bash
# Install missing pieces on Ubuntu. Use --plan to preview, update to upgrade.
set -euo pipefail

plan=false
case "$#:${1-}" in
    0:) ;;
    1:--plan) plan=true ;;
    *) echo "Usage: ./bootstrap.sh [--plan]" >&2; exit 2 ;;
esac

repo="$(cd -- "$(dirname -- "$(readlink -f -- "${BASH_SOURCE[0]}")")" && pwd)"
cd -- "$repo"

APT_PACKAGES=(
    # general tools
    btop fzf git jq ripgrep tmux tree unzip wget xz-utils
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
apt_repo_known() {
    local file
    for file in /etc/apt/sources.list /etc/apt/sources.list.d/*.{list,sources}; do
        [ -f "$file" ] || continue
        if grep -E '^[[:space:]]*(deb |URIs:)' "$file" | grep -F -- "$1" >/dev/null; then
            return 0
        fi
    done
    return 1
}
apt_install() {
    local package missing=()
    for package in "$@"; do
        if [[ $(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null) != installed ]]; then
            missing+=("$package")
        fi
    done
    if ((${#missing[@]})); then
        echo "Install: ${missing[*]}"
        if ! $plan; then
            sudo apt-get update
            sudo apt-get install -y "${missing[@]}"
        fi
    fi
}

check_desktop_environment() {
    step "desktop environment"
    local active file setting pending=()
    if ! active=$(systemctl --user show-environment 2>/dev/null); then
        echo "Cannot check desktop settings: systemd user manager unavailable."
        return 0
    fi

    # Compare only our simple KEY=value entries. Never source environment.d as shell code.
    for file in {locale,t3code}/.config/environment.d/*.conf; do
        while IFS= read -r setting; do
            [[ $setting =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || continue
            setting=${setting//"\${HOME}"/"$HOME"}
            if ! grep -Fxq -- "$setting" <<< "$active"; then
                pending+=("${setting%%=*}")
            fi
        done < "$file"
    done

    if ((${#pending[@]})); then
        echo "Pending in the systemd user manager: ${pending[*]}"
        echo "After bootstrap, run: systemctl --user daemon-reload"
        echo "Log out and back in to refresh the whole desktop."
    else
        echo "Locale and T3 Code settings are active in the systemd user manager."
    fi
}

step "prerequisites"
prerequisites=(ca-certificates curl stow)
apt_repo_known fish-shell/release-4 || prerequisites+=(software-properties-common)
apt_install "${prerequisites[@]}"

# Preview both groups before linking anything. Never move existing files.
step "dotfiles (Stow preview)"
preview_stow() {
    stow --simulate --verbose --target="$HOME" "$@" 2>&1 | awk -v packages="$*" '
        /^(LINK|UNLINK|MKDIR|RMDIR):/ { changes++; next }
        /^WARNING: in simulation mode/ { next }
        { print }
        END { print packages ": " changes+0 " proposed operations" }
    '
}

blocked=false
if stow --version >/dev/null 2>&1; then
    preview_stow "${STOW_FOLDED[@]}" || blocked=true
    preview_stow --no-folding "${STOW_UNFOLDED[@]}" || blocked=true
else
    echo "Cannot preview: install or repair GNU Stow (sudo apt install stow)." >&2
    blocked=true
fi
if $blocked; then
    echo "Resolve the reported problems and rerun ./bootstrap.sh --plan. No dotfiles changed." >&2
    if ! $plan; then exit 1; fi
fi

step "apt repositories"
if ! apt_repo_known cli.github.com/packages; then
    echo "Add GitHub CLI repository"
    if ! $plan; then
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
fi
if ! apt_repo_known packages.cloud.google.com/apt; then
    echo "Add Google Cloud CLI repository"
    if ! $plan; then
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
fi
if ! apt_repo_known fish-shell/release-4; then
    echo "Add Fish repository"
    if ! $plan; then sudo add-apt-repository -y --no-update ppa:fish-shell/release-4; fi
fi

step "apt packages"
apt_install "${APT_PACKAGES[@]}"

# Use the intended environment even before Stow has linked it.
# shellcheck source=shell/.config/shell/env.sh
. "$repo/shell/.config/shell/env.sh"
font_dir="$HOME/.local/share/fonts/Meslo"
if $plan; then
    step "user tools"
    if have mise; then
        # Even a mise dry run writes cache and state files.
        scratch=$(mktemp -d)
        trap 'rm -rf -- "$scratch"' EXIT
        MISE_CONFIG_DIR="$repo/mise/.config/mise" MISE_CACHE_DIR="$scratch/cache" \
            MISE_STATE_DIR="$scratch/state" mise install --dry-run
    else
        echo "Install mise and the tools in mise/.config/mise/config.toml"
    fi
    for tool in claude codex pi devtunnel ghostty; do
        have "$tool" || echo "Install $tool"
    done
    [ -d "$font_dir" ] || echo "Install Meslo Nerd Font"
    [ -e "$HOME/.local/bin/docker" ] || echo "Link docker to Podman"
    if ! gh extension list 2>/dev/null | grep '^gh stack' >/dev/null; then
        echo "Install gh stack after gh auth login"
    fi
    check_desktop_environment
    if $blocked; then exit 1; fi
    exit 0
fi

step "dotfiles"
stow --target="$HOME" "${STOW_FOLDED[@]}"
stow --target="$HOME" --no-folding "${STOW_UNFOLDED[@]}"

step "mise and the tools in mise/.config/mise/config.toml"
config_dir=${MISE_CONFIG_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/mise}
if [[ ! $config_dir/config.toml -ef mise/.config/mise/config.toml ]]; then
    echo "Expected $config_dir/config.toml to point to this checkout's mise config." >&2
    exit 1
fi
have mise || curl -fsSL https://mise.run | MISE_INSTALL_HELP=0 sh
mise install

step "AI coding tools (each one updates itself afterwards)"
have claude || curl -fsSL https://claude.ai/install.sh | bash
have codex || curl -fsSL https://chatgpt.com/codex/install.sh | CODEX_NON_INTERACTIVE=1 sh
have pi || curl -fsSL https://pi.dev/install.sh | sh

step "Meslo Nerd Font"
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

"$repo/install/verify.sh"
for tool in gh gcloud fish docker claude codex pi devtunnel ghostty update; do
    have "$tool" || { echo "Missing command: $tool" >&2; exit 1; }
done

check_desktop_environment
step "done"
