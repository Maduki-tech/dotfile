# Quickshell reload and verification

Steps for changing QML files or `IpcHandler` definitions under `quickshell/.config/quickshell/`.

## Stow before reloading

1. When adding a new QML directory or state singleton, run Stow before editing `shell.qml`:

```bash
cd ~/dotfile
stow --no-folding --restow -t "$HOME" quickshell
```

2. If `shell.qml` was edited before Stow created the symlinks, Quickshell logs an unresolvable import and does not watch the newly created symlink. Trigger a reload afterward:

```bash
touch ~/.config/quickshell/shell.qml
```

## IPC handler naming

Avoid naming `IpcHandler` functions `show`, `call`, or `list`. Quickshell's CLI parses those as `qs ipc` subcommands instead of function names (`./scripts/check.sh` enforces this).

## Live verification

Run all four checks before calling a Quickshell change done:

1. **Config loaded cleanly:** `qs log | tail -n 20` ends with `Configuration Loaded` and no new errors.
2. **IPC target registered:** `qs ipc show` lists the new target and functions.
3. **Direct IPC call succeeds:** invoke `qs ipc call <target> <fn> [args]` directly without `>/dev/null 2>&1 || true` so CLI errors surface.
4. **Overlay surface mounted:** for `PanelWindow` overlays, trigger the window and confirm its namespace appears in `hyprctl layers`.
