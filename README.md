# dotfile

Minimal standalone dotfiles for a fresh plain Arch Linux + Hyprland setup with zero Omarchy dependencies. Managed with GNU Stow targeting `$HOME`.

## Included

- `agents`: global `~/.agents/AGENTS.md` and `~/.agents/skills/` (all personal skills, no Omarchy skills)
- `pi`: `~/.pi/agent/` config (`settings.json`, `agents/`, `extensions/`, `themes/catppuccin-macchiato.json`, `AGENTS.md` link, with no tokens or session state)
- `hypr`: standard `hyprland.conf` (monitors, `us,de` keyboard, touchpad, `SUPER` bindings, lid switch)
- `waybar`: minimal status bar (workspaces, clock, tray, network, bluetooth, audio, cpu, battery)
- `fuzzel`: Wayland app launcher
- `mako`: Wayland notifications
- `ghostty`: terminal config with built-in Catppuccin Mocha theme
- `nvim`: LazyVim configuration with standalone `catppuccin-mocha` theme
- `bash`: clean `.bashrc` and `.bash_profile` (activates `mise`, auto-starts Hyprland on TTY1)
- `mise`: installs `pi`, `claude`, `antigravity-cli` (`agy`), `node`, `python`, and `gh`
- `herdr`: Herdr CLI configuration
- `herdr-app`: Herdr GUI configuration (`settings.json`, `keys.json`, custom `my-main.json` layout, and `my-agents`/`my-files`/`my-tabs` mods) and project switcher scripts in `script`

## Fresh Arch install

```bash
git clone https://github.com/Maduki-tech/dotfile.git ~/dotfile
cd ~/dotfile
./install.sh
```

## Main Hyprland shortcuts

- `SUPER + Return`: Ghostty terminal
- `SUPER + Space`: Fuzzel launcher
- `SUPER + A`: Herdr GUI (`herdr-app`)
- `SUPER + B`: Firefox
- `SUPER + Q`: Close window
- `SUPER + 1..9`: Switch workspace
- `SUPER + h/j/k/l`: Move focus
- `Print`: Region screenshot to clipboard
