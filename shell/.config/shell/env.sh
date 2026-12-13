# Shared terminal environment: every PATH entry and tool variable lives here.
# POSIX sh. Sourced by Bash (.profile, .bashrc) and by interactive-shell, which
# then starts Fish, so Fish inherits it.
shell_prepend_path() {
    # Move an inherited entry instead of leaving it behind older binaries.
    shell_path=":$PATH:"
    case "$shell_path" in
        *:"$1":*) shell_path="${shell_path%%:"$1":*}:${shell_path#*:"$1":}" ;;
    esac
    shell_path=${shell_path#:}
    PATH="$1${shell_path:+:${shell_path%:}}"
    export PATH
}

shell_data_home="${XDG_DATA_HOME:-$HOME/.local/share}"

# Keep tool data out of dotdirs in $HOME.
export CARGO_HOME="$shell_data_home/cargo"
export RUSTUP_HOME="$shell_data_home/rustup"
export PNPM_HOME="$shell_data_home/pnpm"
export PULUMI_HOME="$shell_data_home/pulumi"

# Lowest priority first; the last line wins.
shell_prepend_path "$HOME/go/bin"              # go install
shell_prepend_path "$PNPM_HOME/bin"            # pnpm add --global
shell_prepend_path "$CARGO_HOME/bin"           # cargo install
shell_prepend_path "$HOME/.local/bin"          # mise, AI tools, Ghostty, devtunnel
shell_prepend_path "${MISE_DATA_DIR:-$shell_data_home/mise}/shims" # managed tools first

export EDITOR=nvim

# Make Node.js and Python `requests` CLIs (Azure CLI among them) trust the
# system CA store instead of the roots they bundle. --use-openssl-ca replaces
# Node's bundled roots; it conflicts with --use-bundled-ca, so drop that.
case " ${NODE_OPTIONS-} " in
    *" --use-bundled-ca "*)
        NODE_OPTIONS=$(printf '%s' "$NODE_OPTIONS" | sed 's/--use-bundled-ca//g')
        ;;
esac
case " ${NODE_OPTIONS-} " in
    *" --use-openssl-ca "*) ;;
    *) NODE_OPTIONS="${NODE_OPTIONS:+$NODE_OPTIONS }--use-openssl-ca" ;;
esac
export NODE_OPTIONS
export REQUESTS_CA_BUNDLE="${REQUESTS_CA_BUNDLE:-/etc/ssl/certs/ca-certificates.crt}"

unset shell_data_home shell_path
unset -f shell_prepend_path
