# dotfile

Minimal standalone dotfiles for a fresh plain Arch Linux + Hyprland setup with zero Omarchy dependencies. Managed with GNU Stow targeting `$HOME`.

## Included

- `agents`: global `~/.agents/AGENTS.md` and `~/.agents/skills/` (all personal skills, no Omarchy skills)
- `pi`: `~/.pi/agent/` config (`settings.json`, `agents/`, `extensions/`, `themes/catppuccin-macchiato.json`, `AGENTS.md` link, with no tokens or session state)
- `hypr`: standard `hyprland.conf` (monitors, `us,de` keyboard, touchpad, `SUPER` bindings, lid switch)
- `quickshell`: standalone pure-QML desktop shell (top bar, app launcher, dashboard, OSD, notifications, session menu)
- `ghostty`: terminal config with built-in Catppuccin Mocha theme
- `nvim`: LazyVim configuration with standalone `catppuccin-mocha` theme
- `zsh`: `.zshrc` and `.zprofile` (autosuggestions, syntax highlighting, auto-starts Hyprland on TTY1)
- `theme`: GTK 3/4 dark settings and `xdg-desktop-portal` config
- `herdr-app`: Herdr GUI configuration (`settings.json`, `keys.json`, custom `my-main.json` layout, and `my-agents`/`my-files`/`my-tabs` mods) and project switcher script in `script`

## Fresh Arch install

```bash
git clone https://github.com/Maduki-tech/dotfile.git ~/dotfile
cd ~/dotfile
./install.sh
```

## Main Hyprland shortcuts

- `SUPER + Return`: Ghostty terminal
- `SUPER + Space`: Quickshell app launcher
- `SUPER + D`: Quickshell dashboard
- `SUPER + Escape`: Quickshell session menu
- `SUPER + A`: Herdr GUI (`herdr-app`)
- `SUPER + B`: Google Chrome
- `SUPER + E`: Nautilus file browser
- `SUPER + Q`: Close window
- `SUPER + 1..9`: Switch workspace
- `SUPER + h/j/k/l`: Move focus
- `Print`: Region screenshot to clipboard
