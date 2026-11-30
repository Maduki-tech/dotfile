# CLAUDE.md

Personal dotfiles for a clean plain Arch Linux + Hyprland setup with no Omarchy dependencies.

## Structure

Every top-level package directory mirrors `$HOME` and is deployed with GNU Stow using `--no-folding` so runtime state (like `~/.pi/agent/auth.json` or `extensions/node_modules/`) stays outside this git repo:

```bash
cd ~/dotfile
stow --no-folding --restow -t "$HOME" agents chrome ghostty herdr-app hypr nvim pi quickshell script starship theme zsh
```

Packages:
- `agents/`: `.agents/AGENTS.md`, `.agents/skills/`
- `chrome/`: `.config/chrome-flags.conf`
- `ghostty/`: `.config/ghostty/config`
- `herdr-app/`: `.config/herdr-app/settings.json`, `keys.json`, `layouts/my-main.json`, `mods/my-*`
- `hypr/`: `.config/hypr/hyprland.conf`, `.config/hypr/hyprland.lua`, `.config/hypr/scripts/laptop-display.sh`
- `nvim/`: `.config/nvim/` (LazyVim)
- `pi/`: `.pi/agent/settings.json`, `agents/`, `extensions/`, `themes/`, `AGENTS.md`
- `quickshell/`: `.config/quickshell/` (Caelestia-style pure-QML bar, launcher, dashboard, OSD, notifications, session menu)
- `script/`: `.config/script/herdr-app-sessiongod.sh`, `.config/script/obs-ctl.sh` (Hyprland Super+F1..F11 to OBS via obs-websocket)
- `obs/` (not stowed): seed `basic/profiles/Creator/` and `basic/scenes/Creator.json`, copied by `install.sh` with no clobber because OBS rewrites its files on save. The stream key (`service.json`) stays out of git.
- `starship/`: `.config/starship.toml`
- `theme/`: `.config/gtk-3.0/settings.ini`, `.config/gtk-4.0/settings.ini`, `.config/xdg-desktop-portal/hyprland-portals.conf`
- `zsh/`: `.zshrc`, `.zprofile`

## Bootstrap

`./install.sh` installs packages from `packages.txt` via `pacman`, installs AUR packages (`google-chrome`, `antigravity-cli`) via `yay`, enables core services (`NetworkManager`, `bluetooth`, `power-profiles-daemon`, `ufw`), stows all packages into `$HOME`, configures dark mode and default browser, installs `claude` and `pi`, and installs Pi extension dependencies and packages (`pi-claude-code`, `pi-agy`, `pi-fff`, `ponytail`).

When asked to install, bootstrap, or verify a fresh Arch Linux setup (or troubleshoot a new machine install), read and follow `docs/fresh-arch-install.md`.

## Rules when editing

- Keep all configs standalone and Omarchy-free (no `omarchy-*` commands, no `/usr/share/omarchy` paths, no `~/.local/state/omarchy` imports).
- Never commit auth tokens, session files, `node_modules/`, or logs under `pi/` or `herdr-app/`.
- Run `./scripts/check.sh` after editing configs or scripts (also runs in `.githooks/pre-commit`).
- When editing Quickshell QML or IPC handlers, read `docs/quickshell.md` for reload and live verification steps.

## Agent skills

### Issue tracker

Issues and specs are tracked in GitHub Issues for `Maduki-tech/dotfile` using the `gh` CLI. See `docs/agents/issue-tracker.md`.

### Triage labels

Uses the five default triage labels (`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`). See `docs/agents/triage-labels.md`.

### Domain docs

Single-context layout (`GLOSSARY.md` and `docs/adr/` at the repo root). See `docs/agents/domain.md`.
