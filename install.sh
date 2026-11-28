#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES=(agents bash fuzzel ghostty herdr herdr-app hypr mako mise nvim pi script waybar)

echo "==> Installing official Arch packages"
mapfile -t PACMAN_PKGS < <(grep -Ev '^\s*(#|$)' "$DOTFILES_DIR/packages.txt")
sudo pacman -Syu --needed --noconfirm "${PACMAN_PKGS[@]}"

echo "==> Enabling core services"
sudo systemctl enable --now NetworkManager bluetooth

echo "==> Preparing config directories"
mkdir -p \
  "$HOME/.agents/skills" \
  "$HOME/.config/fuzzel" \
  "$HOME/.config/ghostty" \
  "$HOME/.config/herdr" \
  "$HOME/.config/herdr-app/layouts" \
  "$HOME/.config/herdr-app/mods" \
  "$HOME/.config/hypr/scripts" \
  "$HOME/.config/mako" \
  "$HOME/.config/mise" \
  "$HOME/.config/nvim" \
  "$HOME/.config/script" \
  "$HOME/.config/waybar" \
  "$HOME/.pi/agent/agents" \
  "$HOME/.pi/agent/extensions" \
  "$HOME/.pi/agent/themes" \
  "$HOME/.local/bin"

# Back up default Arch shell files if they are regular files so stow does not conflict
for f in .bashrc .bash_profile; do
  if [[ -f "$HOME/$f" && ! -L "$HOME/$f" ]]; then
    mv "$HOME/$f" "$HOME/$f.pre-dotfile.bak"
    echo "Backed up existing ~/$f to ~/$f.pre-dotfile.bak"
  fi
done

echo "==> Stowing dotfiles into $HOME"
cd "$DOTFILES_DIR"
stow --no-folding --restow -t "$HOME" "${PACKAGES[@]}"
ln -sfn "$HOME/.agents/AGENTS.md" "$HOME/.pi/agent/AGENTS.md"

echo "==> Installing coding agents and runtimes via mise (pi, claude, antigravity-cli, node, python, gh)"
mise trust "$HOME/.config/mise/config.toml" 2>/dev/null || true
mise install
eval "$(mise activate bash)"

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

echo "==> Installing Herdr CLI and Herdr GUI"
if ! command -v herdr >/dev/null 2>&1; then
  curl -fsSL https://herdr.dev/install.sh | sh
else
  echo "herdr already installed: $(command -v herdr)"
fi

if ! command -v herdr-app >/dev/null 2>&1; then
  echo "Note: if herdr-app was not installed by herdr.dev/install.sh, install the Herdr GUI release into ~/.local/share/herdr-app and symlink ~/.local/bin/herdr-app."
fi

cat <<'EOF'

Done. Next steps after reboot or starting Hyprland:
1. Run `agy` and `claude` once to complete OAuth login in Firefox.
2. Verify Pi with Claude Code: `pi -p --no-session --model claude-code/claude-opus-5-5 "reply with ok"`
3. Run `nvim` once so LazyVim installs its plugins.
EOF
