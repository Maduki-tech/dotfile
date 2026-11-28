# Fresh Arch Linux install runbook

Follow these steps in order when setting up this dotfiles repo on a newly installed plain Arch Linux machine. Every step has a checkable exit condition. Complete each step before moving to the next.

## 1. Preflight

Confirm the target machine matches expectations before changing system state:

- Verify `/etc/arch-release` exists.
- Verify the current user is non-root and `sudo -v` succeeds.
- Verify network access with `ping -c 1 archlinux.org`.
- Verify this repo is checked out at `~/dotfile`.

If the machine is not Arch Linux or already has another desktop environment configured, stop and ask the user how to proceed.

Done when: Arch Linux, `sudo`, network, and repo path are all confirmed.

## 2. Clear stow conflicts

GNU Stow runs with `--no-folding` and will abort if a regular file already exists at a target path. `install.sh` backs up `~/.zshrc` and `~/.zprofile`, but other files can collide if Hyprland or another tool ran before bootstrap.

Check these target paths and move any existing regular (non-symlink) file to `<path>.pre-dotfile.bak`:

- `~/.config/hypr/hyprland.conf`
- `~/.config/waybar/config.jsonc`, `~/.config/waybar/style.css`
- `~/.config/mako/config`
- `~/.config/fuzzel/fuzzel.ini`
- `~/.config/ghostty/config`
- `~/.config/nvim/init.lua`

Done when: none of the target paths contain a non-symlink regular file.

## 3. Run bootstrap

Run `./install.sh` from `~/dotfile`.

`install.sh` is the single source of truth for base packages (`packages.txt`), AUR packages (`google-chrome`, `antigravity-cli`), core services (`NetworkManager`, `bluetooth`, `power-profiles-daemon`, `ufw`), stow deployment, `claude`, `pi`, and Pi extension dependencies and packages. Do not re-run those steps manually unless `install.sh` fails partway through.

If `install.sh` fails on a single step, fix the root cause and re-run `./install.sh` (it is safe to re-run).

Done when: `./install.sh` exits 0 and stowed symlinks exist under `$HOME`.

## 4. Close post-bootstrap gaps

Inspect what is still missing on this machine and close the core gaps. Ask the user once before installing extra packages outside `packages.txt`.

### Core desktop and CLI plumbing

Check each item and offer to install or configure any that are missing:

- **Wayland portals and `xdg-open`.** Ensure `xdg-desktop-portal-gtk` and `xdg-utils` are installed so file pickers and browser OAuth flows (`claude`, `agy`, `gh`) work. Confirm `hypr/.config/hypr/hyprland.conf` runs `dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP`.
- **Fonts, icons, and dark mode.** Ensure `noto-fonts`, `noto-fonts-emoji`, and an icon theme (such as `papirus-icon-theme`) are installed for Chrome and Fuzzel. Set dark preference with `gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'` and install `qt5-wayland` and `qt6-wayland` for Qt apps.
- **Audio and basic Arch tools.** Ensure `pipewire-alsa`, `openssh`, `less`, `man-db`, `man-pages`, `libnotify`, and `xdg-user-dirs` are installed. Run `xdg-user-dirs-update` if `~/Downloads` does not exist.
- **Git identity.** Check `git config --global user.name` and `user.email`. If unset, ask the user and set them along with `git config --global init.defaultBranch main`.

### Laptop branch (only if `/sys/class/power_supply/BAT*` exists)

- Offer `hyprlock` and `hypridle` so lid close and suspend lock the session, plus a lock keybind in `hyprland.conf`.
- Offer `power-profiles-daemon` or `tlp` for battery management.
- Once inside Hyprland, run `hyprctl monitors` and verify that the monitor names and coordinates in `hypr/.config/hypr/hyprland.conf` and `hypr/.config/hypr/scripts/laptop-display.sh` match this hardware without overlapping positions.

### Optional extras

Ask the user once which of these they want, then install only the selected ones:

- `gnome-keyring` (Secret Service for apps and browsers)
- `pavucontrol` or `wiremix` (audio sink switcher) and `bluetui` or `blueman` (Bluetooth UI)
- `playerctl` (media keys)
- `hyprpaper` or `swaybg` (wallpaper)
- `yazi` or `thunar` plus `gvfs` and `udiskie` (file manager and USB mounts)
- `ufw`, `btop`, `zip`, `7zip`, `pacman-contrib`
- An AUR helper (`paru` or `yay`)

If you add packages or config changes that the user wants persisted across reinstalls, update `packages.txt` and the corresponding stow package in `~/dotfile`, then re-stow.

Done when: all core plumbing items are verified or explicitly declined by the user, and any selected extras are installed.

## 5. Human handoff

Tell the user to complete the interactive steps an agent cannot perform:

1. Log in on TTY1 (`.zprofile` starts Hyprland automatically) or reboot into Hyprland.
2. Run `agy` and `claude` once to finish OAuth login in Chrome.
3. Run `gh auth login` or set up SSH keys in `~/.ssh` and add the public key to GitHub.
4. Open `nvim` once so LazyVim installs its plugins.
5. If `command -v herdr-app` is empty, install the Herdr GUI release into `~/.local/share/herdr-app` and symlink `~/.local/bin/herdr-app`.

Done when: the user confirms interactive logins are complete (or stops here for a headless pre-login install).

## 6. Verify

Run these checks and report pass or fail for each:

- `git -C ~/dotfile status` shows no untracked runtime state, tokens, or `node_modules`.
- `systemctl is-active NetworkManager bluetooth power-profiles-daemon ufw` returns `active` for all four.
- `command -v pi claude agy gh npm` resolves every binary.
- Inside Hyprland: `hyprctl monitors` lists the expected displays, `wpctl status` shows audio sinks, `command -v xdg-open` succeeds, and `notify-send "setup" "ok"` displays via `mako`.
- After OAuth login: `pi -p --no-session --model claude-code/claude-opus-5-5 "reply with ok"` returns `ok`.

Done when: every check passes or any remaining failure has a clear next action.

## Guardrails

- Keep all configs standalone and Omarchy-free. Never add `omarchy-*` commands, `/usr/share/omarchy` paths, or `~/.local/state/omarchy` imports.
- Keep auth tokens, session files, `node_modules/`, and logs outside `~/dotfile`.
