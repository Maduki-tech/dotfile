# Ensure user-local binaries and mobile dev SDKs are configured for login sessions and Hyprland
export JAVA_HOME="/usr/lib/jvm/java-17-openjdk"
export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"

typeset -U path
path=("$HOME/.local/bin" "$HOME/.cargo/bin" "$ANDROID_HOME/cmdline-tools/latest/bin" "$ANDROID_HOME/emulator" "$ANDROID_HOME/platform-tools" $path)
export PATH
