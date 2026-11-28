# CLAUDE.md

Personal dotfiles for a clean plain Arch Linux + Hyprland setup with no Omarchy dependencies.

## Structure

Every top-level package directory mirrors `$HOME` and is deployed with GNU Stow using `--no-folding` so runtime state (like `~/.pi/agent/auth.json`, `extensions/node_modules/`, or `~/.config/herdr/session.json`) stays outside this git repo:

```bash
cd ~/dotfile
stow --no-folding --restow -t "$HOME" agents bash fuzzel ghostty herdr herdr-app hypr mako mise nvim pi script waybar
```

Packages:
- `agents/`: `.agents/AGENTS.md`, `.agents/skills/`
- `bash/`: `.bashrc`, `.bash_profile`
- `fuzzel/`: `.config/fuzzel/fuzzel.ini`
- `ghostty/`: `.config/ghostty/config`
- `herdr/`: `.config/herdr/config.toml`
- `herdr-app/`: `.config/herdr-app/settings.json`, `keys.json`, `layouts/my-main.json`, `mods/my-*`
- `hypr/`: `.config/hypr/hyprland.conf`, `.config/hypr/scripts/laptop-display.sh`
- `mako/`: `.config/mako/config`
- `mise/`: `.config/mise/config.toml` (`pi`, `claude`, `antigravity-cli`, `node`, `python`, `gh`)
- `nvim/`: `.config/nvim/` (LazyVim)
- `pi/`: `.pi/agent/settings.json`, `agents/`, `extensions/`, `themes/`, `AGENTS.md`
- `script/`: `.config/script/herdr-sessiongod.sh`, `herdr-app-sessiongod.sh`
- `waybar/`: `.config/waybar/config.jsonc`, `style.css`

## Bootstrap

`./install.sh` installs packages from `packages.txt` via `pacman`, enables `NetworkManager` and `bluetooth`, stows all packages into `$HOME`, runs `mise install`, installs Pi extension dependencies and packages (`pi-claude-code`, `pi-agy`, `pi-fff`, `ponytail`), and installs `herdr`.

When asked to install, bootstrap, or verify a fresh Arch Linux setup (or troubleshoot a new machine install), read and follow `docs/fresh-arch-install.md`.

## Rules when editing

- Keep all configs standalone and Omarchy-free (no `omarchy-*` commands, no `/usr/share/omarchy` paths, no `~/.local/state/omarchy` imports).
- Never commit auth tokens, session files, `node_modules/`, or logs under `pi/` or `herdr/`.
