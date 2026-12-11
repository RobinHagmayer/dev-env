# My personal development environment

Config files and setup scripts for my Ubuntu workstation. Nothing in here pins
an exact version: tools follow upstream and are updated with their normal
update command.

## Where things are configured

| What | Configured in | Update with |
|---|---|---|
| Config files (shell, Fish, Git, Neovim, Ghostty, ...) | one directory per program, linked into `~` by GNU Stow | edit the file, it is live |
| `PATH` and tool environment variables | [shell/.config/shell/env.sh](shell/.config/shell/env.sh) | edit the file, open a new terminal |
| Developer tools: Node.js, pnpm, Go, Rust, Zig, uv, Pulumi, Neovim, tree-sitter, ghq | [mise/.config/mise/config.toml](mise/.config/mise/config.toml) | `mise up` |
| System packages, including Fish, `gh`, `gcloud` and Podman | `APT_PACKAGES` in [bootstrap.sh](bootstrap.sh) | `sudo apt upgrade` |
| Claude Code, Codex, Pi | installed once by `bootstrap.sh`, no version here | they update themselves (or through T3 Code) |
| Ghostty | `VERSION` in [install/ghostty.sh](install/ghostty.sh) | raise `VERSION`, rerun the script |
| Dev Tunnels | [install/devtunnel.sh](install/devtunnel.sh) | rerun the script |
| `gh stack` extension | `bootstrap.sh` | `gh extension upgrade --all` |
| Meslo Nerd Font | `bootstrap.sh` | delete `~/.local/share/fonts/Meslo`, rerun `bootstrap.sh` |

## New machine

```sh
sudo apt install git
git clone git@github.com:RobinHagmayer/dev-env.git ~/.dotfiles
~/.dotfiles/bootstrap.sh
```

`bootstrap.sh` is safe to rerun: it skips what is already there and only asks
for sudo when an apt package or repository is missing. Existing `~/.bashrc` and
`~/.profile` are moved to `*.before-dotfiles`. Afterwards, by hand:

- Log out and back in, so the desktop session gets the new environment.
- Sign in: `gh auth login`, `gcloud init`, `pulumi login`,
  `devtunnel user login`, and the AI tools on first start.
- Rerun `bootstrap.sh` after `gh auth login` to get the `gh stack` extension.
- Apply the Pi preferences: `bash pi/apply-settings.sh` (see below).
- Company software through the approved channels: Intune Portal, NinjaOne,
  Zscaler, Microsoft Edge, the NVIDIA driver. Then the `intune` package below.
- Desktop apps: Flatpaks (Discord, Obsidian, ONLYOFFICE), Neo4j Desktop.

## Updating

```sh
sudo apt update && sudo apt upgrade   # system packages, fish, gh, gcloud
mise up                               # developer tools, within config.toml
mise self-update                      # mise itself
```

`mise outdated --bump` also lists releases outside the ranges in `config.toml`,
such as a new Node.js major. To move to one: `mise use -g node@26`.

mise, uv and pnpm all wait three days before taking a new release
(`minimum_release_age`, `exclude-newer`, `minimumReleaseAge`).

## Shell

Bash stays the login shell. Ghostty and Kitty launch
`~/.local/bin/interactive-shell`, which sources `env.sh` and then replaces
itself with Fish (or starts Bash if Fish is missing, so a broken setup never
closes the terminal). Bash sources the same `env.sh`, so both shells and the
desktop session share one environment file.

mise is used through its shims in `~/.local/share/mise/shims`, which `env.sh`
puts on `PATH`. There is no `mise activate` hook in any shell. A project can
still choose its own versions with a `mise.toml`.

For a terminal other than Ghostty or Kitty, set its command to
`~/.local/bin/interactive-shell`. In an already-running terminal:

```sh
exec ~/.local/bin/interactive-shell
```

Fish's mutable `fish_variables` stays local. `bash/.bashrc` is Ubuntu's stock
`/etc/skel/.bashrc` with the `env.sh` loader added on top; after a distro
upgrade, refresh it from there and keep the loader block.

## Stow packages

`bootstrap.sh` links the packages listed at its top. By hand:

```sh
stow --simulate --verbose --no-folding fish   # preview
stow --no-folding fish
```

`--no-folding` links file by file, so programs can keep untracked files next to
the tracked ones. `git`, `nvim` and `nvim-legacy` are linked as whole
directories instead. Do not use `--adopt` blindly: it moves existing local files
into the repository.

Not linked by `bootstrap.sh`: `intune` (corporate machines, see below), `kitty`
and `scripts`.

## Neovim

`nvim` is the current config and needs Neovim 0.12, which mise provides. The
previous config stays available as `nvim-legacy` (its own command and app
directories). See [nvim/README.md](nvim/README.md) for keymaps,
Effect/Oxlint project setup, updates, tests and rollback.

Use **Space ?** for contextual actions, **Space h h** for the guide, and
**Space u h** for health.

## Regional formats (German dates, currency and units, English UI)

The `locale` package keeps the display language English (`LANG=en_US.UTF-8`,
with `LANGUAGE=en_GB:en`, see below) but sets the regional formats (`LC_TIME`,
`LC_MONETARY`, `LC_NUMERIC`, `LC_MEASUREMENT`, `LC_PAPER`) to `de_DE.UTF-8` through
`~/.config/environment.d/`. Unlike `shell/env.sh`, the systemd user session
reads this, so desktop apps such as Microsoft Edge inherit it. Generate the
locale first, then stow and log out and back in:

```sh
sudo apt install language-pack-de   # bootstrap.sh does this
stow --no-folding locale
```

In Edge, set Settings > Languages > "Share additional operating system region"
to the fuller option. That setting lives in the browser profile and is not
tracked here. Edge web content follows `LC_TIME`, but Chromium formats native
time pickers (`<input type="time">`, e.g. the HaloPSA timesheet start and
finish times) with its UI locale, which comes from `LANGUAGE`/`LC_MESSAGES`/`LANG`.
With `en_US` they show AM/PM, so the package also sets `LANGUAGE=en_GB:en`:
English UI, 24-hour pickers. Other gettext apps use British spellings as a side
effect.

## T3 Code data directory

T3 Code does not follow XDG and writes everything to `~/.t3`. The `t3code`
package sets `T3CODE_HOME=~/.local/share/t3` through `~/.config/environment.d/`,
so the desktop app, the `t3` CLI in GNOME terminals, and `t3 service install`
(which records the value in its unit) all use it. SSH and TTY logins do not read
`environment.d`; add the export to `shell/env.sh` if `t3` is needed there.

Stow it, then log out and back in **before** first launching T3 Code, or it
recreates `~/.t3`:

```sh
stow --no-folding t3code
```

## Shared agent skills

The `agents` package tracks `~/.agents/skills` and `~/.agents/skill-sources.toml`.
These are the shared skills retained for a new installation. Restore them with:

```sh
stow --no-folding agents
```

The `--no-folding` option keeps `~/.agents` as a real directory and links its
files into this repository, including all skill assets and helper scripts.

On this machine, `~/.claude/skills` already links to `~/.agents/skills`. To restore
that link on a fresh installation, when `~/.claude/skills` does not exist:

```sh
mkdir -p ~/.claude
ln -s ../.agents/skills ~/.claude/skills
```

Codex's built-in skills can be recreated by Codex. Skills outside
`~/.agents/skills` are not part of the retained backup set.

## Pi coding agent

Pi separates tracked preferences from mutable local settings:

- `pi/settings.template.json` contains intentional preferences only.
- `pi/.pi/agent/themes/` and `prompts/` are deployed through Stow.
- `~/.pi/agent/settings.json` is a local file, **not a symlink**. Pi can update
  bookkeeping such as `lastChangelogVersion` without dirtying this repository.

Restore from the repository root:

```sh
stow --simulate --verbose --no-folding pi
stow --no-folding pi
bash pi/apply-settings.sh
```

The script merges the template over local settings: objects merge recursively,
template values win, and arrays are replaced. Unspecified local fields survive.
It backs up changed settings to a timestamped `settings.json.<date>.bak`, leaves an already-applied file alone, preserves permissions,
and refuses to replace a symlink. `PI_CODING_AGENT_DIR` overrides the settings
location; Stow still targets the usual HOME paths. Close Pi before applying
settings to avoid concurrent writes, then restart it or run `/reload`.

When changing a preference through `/settings`, copy only the intended change
into the template. Reapply deliberately, not on every launch. Do not copy Pi's
bookkeeping into the template. Credentials (`auth.json`), trust decisions,
sessions, logs, model caches, downloaded binaries, installation directories,
and generated `git/`, `npm/`, and `node_modules/` contents remain local.

The older `extensions/guardrails.json` and `extensions/web-tools/` sources are
retained for review but excluded from Stow by `pi/.stow-local-ignore`.
The old `pi-guardrails` and `plannotator` package declarations are not restored.
Review compatibility before opting back in; the vendored web-tools extension
would also need its runtime dependencies installed with `pnpm install --prod`.

## Intune automatic check-in (Ubuntu/GNOME, corporate machines)

The `intune` package fixes hands-off Intune background check-in. By default the
shipped `intune-agent` timer looks for the device registration in the wrong
directory, so it never checks in unless the Intune app is opened manually; the
drop-in points it back at `~/.config/intune`, where `intune-portal` actually
writes the registration.

On a machine enrolled in Intune:

```sh
# 1. Enroll first: open "Microsoft Intune" and sign in once (incl. MFA).
#    This creates ~/.config/intune/registration.toml.
# 2. Stow the drop-in and run the setup/verify helper:
stow intune
~/.local/scripts/setup-intune-checkin   # needs the `scripts` package stowed
```

`setup-intune-checkin` checks the prerequisites, reloads the user daemon, and
triggers a test check-in. It also warns if a future package version makes the
workaround unnecessary (in which case: `stow -D intune && systemctl --user daemon-reload`).
See the comments in `intune/.config/systemd/user/intune-agent.service.d/10-fix-statedir.conf`.
