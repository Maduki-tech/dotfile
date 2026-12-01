#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES=(agents chrome ghostty herdr-app hypr nvim pi quickshell script starship theme zsh)

echo "==> Installing official Arch packages"
mapfile -t PACMAN_PKGS < <(grep -Ev '^\s*(#|$)' "$DOTFILES_DIR/packages.txt")
sudo pacman -Syu --needed --noconfirm "${PACMAN_PKGS[@]}"

echo "==> Installing AUR packages (yay-bin, google-chrome, antigravity-cli, limine-snapper-sync, android-sdk-cmdline-tools-latest)"
if ! command -v yay >/dev/null 2>&1; then
  tmp_yay="$(mktemp -d)"
  git clone https://aur.archlinux.org/yay-bin.git "$tmp_yay/yay-bin"
  (cd "$tmp_yay/yay-bin" && makepkg -si --noconfirm)
  rm -rf "$tmp_yay"
fi
yay -S --needed --noconfirm google-chrome antigravity-cli limine-snapper-sync android-sdk-cmdline-tools-latest
yay -S --needed --noconfirm obs-pipewire-audio-capture obs-backgroundremoval obs-cmd

echo "==> Enabling core services"
sudo systemctl enable --now NetworkManager bluetooth power-profiles-daemon ufw sshd tailscaled docker snapper-timeline.timer snapper-cleanup.timer limine-snapper-sync.service
sudo usermod -aG docker,kvm "$USER"
echo "fs.inotify.max_user_watches=524288" | sudo tee /etc/sysctl.d/99-expo-inotify.conf >/dev/null
sudo sysctl --system >/dev/null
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
# OBS rewrites its config files on save, so seed them (no clobber) instead of stowing.
mkdir -p "$HOME/.config/obs-studio/basic"
cp -rn "$DOTFILES_DIR/obs/basic/." "$HOME/.config/obs-studio/basic/"
systemctl --user daemon-reload || true
systemctl --user enable --now bluetooth-agent.service || true

echo "==> Configuring system-wide dark mode, default browser, and file/media apps"
if command -v gsettings >/dev/null 2>&1; then
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark' || true
  gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark' || true
fi
if command -v xdg-settings >/dev/null 2>&1 && [[ -f /usr/share/applications/google-chrome.desktop ]]; then
  xdg-settings set default-web-browser google-chrome.desktop || true
fi
if command -v xdg-mime >/dev/null 2>&1; then
  xdg-mime default org.gnome.Nautilus.desktop inode/directory
  xdg-mime default org.gnome.Loupe.desktop image/png image/jpeg image/gif image/webp image/bmp image/tiff image/svg+xml image/avif image/heic
  xdg-mime default mpv.desktop video/mp4 video/x-matroska video/webm video/quicktime video/x-msvideo video/mpeg video/ogg
fi

echo "==> Configuring Rust toolchain"
if command -v rustup >/dev/null 2>&1; then
  rustup default stable
  rustup component add rust-analyzer
fi

echo "==> Configuring Android SDK and EAS CLI"
if ! command -v eas >/dev/null 2>&1; then
  npm install -g --prefix "$HOME/.local" eas-cli
fi
if [[ -x /opt/android-sdk/cmdline-tools/latest/bin/sdkmanager ]]; then
  export JAVA_HOME="/usr/lib/jvm/java-17-openjdk"
  export ANDROID_HOME="$HOME/Android/Sdk"
  export ANDROID_SDK_ROOT="$ANDROID_HOME"
  mkdir -p "$ANDROID_HOME"
  yes | /opt/android-sdk/cmdline-tools/latest/bin/sdkmanager --sdk_root="$ANDROID_HOME" --licenses >/dev/null || true
  /opt/android-sdk/cmdline-tools/latest/bin/sdkmanager --sdk_root="$ANDROID_HOME" \
    "cmdline-tools;latest" \
    "platform-tools" \
    "emulator" \
    "platforms;android-35" \
    "build-tools;35.0.0" \
    "system-images;android-35;google_apis_playstore;x86_64"
  if [[ ! -d "$HOME/.android/avd/pixel_7.avd" ]]; then
    echo "no" | "$ANDROID_HOME/cmdline-tools/latest/bin/avdmanager" create avd \
      -n pixel_7 \
      -k "system-images;android-35;google_apis_playstore;x86_64" \
      -d "pixel_7" --force
  fi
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

echo "==> Installing ArtCraft suite and Whisper English base model"
mkdir -p "$HOME/.local/opt/artcraft" "$HOME/.local/bin" "$HOME/.local/share/whisper"
install_artcraft_app() {
  local app="$1"
  local tag="$2"
  local ver="${tag#v}"
  if command -v "${app}-cli" >/dev/null 2>&1; then
    return 0
  fi
  local url="https://github.com/storytold/${app}/releases/download/${tag}/${app}-${ver}-linux-x86_64.tar.gz"
  local tmp_dir
  tmp_dir="$(mktemp -d)"
  curl -fSL "$url" -o "$tmp_dir/${app}.tar.gz"
  rm -rf "$HOME/.local/opt/artcraft/${app}"
  mkdir -p "$HOME/.local/opt/artcraft/${app}"
  tar -xzf "$tmp_dir/${app}.tar.gz" --strip-components=1 -C "$HOME/.local/opt/artcraft/${app}"
  rm -rf "$tmp_dir"
  for bin in "$HOME/.local/opt/artcraft/${app}/bin/"*; do
    ln -sfn "$bin" "$HOME/.local/bin/$(basename "$bin")"
  done
  if [[ -d "$HOME/.local/opt/artcraft/${app}/share" ]]; then
    cp -rn "$HOME/.local/opt/artcraft/${app}/share/." "$HOME/.local/share/" 2>/dev/null || true
  fi
}
install_artcraft_app photocraft v0.23.1
install_artcraft_app filmcraft v0.21.0
install_artcraft_app effectcraft v0.26.0
install_artcraft_app soundcraft v0.21.0
if [[ ! -f "$HOME/.local/share/whisper/ggml-base.en.bin" ]]; then
  curl -fSL "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin" -o "$HOME/.local/share/whisper/ggml-base.en.bin"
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
