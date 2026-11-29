#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES=(agents chrome ghostty herdr-app hypr nvim pi quickshell script starship theme zsh)

echo "==> Installing official Arch packages"
mapfile -t PACMAN_PKGS < <(grep -Ev '^\s*(#|$)' "$DOTFILES_DIR/packages.txt")
sudo pacman -Syu --needed --noconfirm "${PACMAN_PKGS[@]}"

echo "==> Installing AUR packages (yay-bin, google-chrome, antigravity-cli, limine-snapper-sync)"
if ! command -v yay >/dev/null 2>&1; then
  tmp_yay="$(mktemp -d)"
  git clone https://aur.archlinux.org/yay-bin.git "$tmp_yay/yay-bin"
  (cd "$tmp_yay/yay-bin" && makepkg -si --noconfirm)
  rm -rf "$tmp_yay"
fi
yay -S --needed --noconfirm google-chrome antigravity-cli limine-snapper-sync

echo "==> Enabling core services"
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon ufw sshd tailscaled snapper-timeline.timer snapper-cleanup.timer limine-snapper-sync.service
sudo ufw allow in on tailscale0 to any port 22 proto tcp
sudo ufw allow 41641/udp
sudo tailscale set --operator="$USER"
systemctl --user enable --now hyprpolkitagent.service || true

echo "==> Preparing config directories"
mkdir -p \
  "$HOME/.agents/skills" \
  "$HOME/.config/ghostty" \
  "$HOME/.config/gtk-3.0" \
  "$HOME/.config/gtk-4.0" \
  "$HOME/.config/herdr-app/layouts" \
  "$HOME/.config/herdr-app/mods" \
  "$HOME/.config/hypr/scripts" \
  "$HOME/.config/nvim" \
  "$HOME/.config/quickshell/bar" \
  "$HOME/.config/quickshell/drawers" \
  "$HOME/.config/quickshell/notifications" \
  "$HOME/.config/quickshell/osd" \
  "$HOME/.config/quickshell/screenshot" \
  "$HOME/.config/quickshell/state" \
  "$HOME/.config/quickshell/theme" \
  "$HOME/.config/script" \
  "$HOME/.config/systemd/user" \
  "$HOME/.config/xdg-desktop-portal" \
  "$HOME/.pi/agent/agents" \
  "$HOME/.pi/agent/extensions" \
  "$HOME/.pi/agent/themes" \
  "$HOME/.local/bin"

# Back up default Arch zsh files if they are regular files so stow does not conflict
for f in .zshrc .zprofile; do
  if [[ -f "$HOME/$f" && ! -L "$HOME/$f" ]]; then
    mv "$HOME/$f" "$HOME/$f.pre-dotfile.bak"
    echo "Backed up existing ~/$f to ~/$f.pre-dotfile.bak"
  fi
done

echo "==> Stowing dotfiles into $HOME"
cd "$DOTFILES_DIR"
git -C "$DOTFILES_DIR" config core.hooksPath .githooks || true
stow --no-folding --restow -t "$HOME" "${PACKAGES[@]}"
ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.pi/agent/AGENTS.md"
systemctl --user daemon-reload || true
systemctl --user enable --now bluetooth-agent.service || true

echo "==> Configuring system-wide dark mode and default browser"
if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' || true
  gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark' || true
fi
if command -v xdg-settings >/dev/null 2>&1 && [[ -f /usr/share/applications/google-chrome.desktop ]]; then
  xdg-settings set default-web-browser google-chrome.desktop || true
fi

echo "==> Configuring Rust toolchain"
if command -v rustup >/dev/null 2>&1; then
  rustup default stable
  rustup component add rust-analyzer
fi

echo "==> Installing Claude Code, Pi, and Superwhisper"
export PATH="$HOME/.local/bin:$HOME/.pi/agent/bin:$PATH"
if ! command -v claude >/dev/null 2>&1; then
  curl -fsSL https://claude.ai/install.sh | bash
fi
if ! command -v pi >/dev/null 2>&1; then
  curl -fsSL https://sh.pi.dev | bash
fi
if ! command -v superwhisper >/dev/null 2>&1; then
  touch "$HOME/.config/hypr/bindings.lua"
  curl -fsSL https://tux.superwhisper.com/install.sh | sh
fi

echo "==> Installing Pi extension dependencies and packages"
if [[ -f "$HOME/.pi/agent/extensions/package-lock.json" ]]; then
  npm ci --prefix "$HOME/.pi/agent/extensions"
fi

if command -v pi >/dev/null 2>&1; then
  pi install https://github.com/earendil-works/pi-claude-code || true
  pi install https://github.com/Maduki-tech/pi-agy || true
  pi install npm:@ff-labs/pi-fff || true
  pi install npm:@dietrichgebert/ponytail || true
fi

echo "==> Checking Herdr GUI"
if ! command -v herdr-app >/dev/null 2>&1; then
  echo "Note: install the Herdr GUI release into ~/.local/share/herdr-app and symlink ~/.local/bin/herdr-app."
fi

cat <<'EOF'

Done. Next steps after reboot or starting Hyprland:
1. Run `agy` and `claude` once to complete OAuth login in Chrome.
2. Verify Pi with Claude Code: `pi -p --no-session --model claude-code/claude-opus-5-5 "reply with ok"`
3. Run `nvim` once so LazyVim installs its plugins.
EOF
