#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

fail=0

echo "==> Shell syntax (bash -n)"
while IFS= read -r -d '' sh_file; do
  if ! bash -n "$sh_file"; then
    fail=1
  fi
done < <(find \
  install.sh \
  scripts \
  .githooks \
  hypr/.config/hypr/scripts \
  script/.config/script \
  -maxdepth 2 -type f \( -name '*.sh' -o -name 'pre-commit' \) -print0 2>/dev/null)

echo "==> Python syntax (py_compile)"
while IFS= read -r -d '' py_file; do
  if ! python3 -m py_compile "$py_file"; then
    fail=1
  fi
done < <(find quickshell/.config/quickshell/scripts -type f -name '*.py' -print0 2>/dev/null)

echo "==> Quickshell IPC contract"
if ! python3 - "$REPO_ROOT" <<'PY'
import pathlib
import re
import sys

root = pathlib.Path(sys.argv[1])
shell_qml = root / "quickshell/.config/quickshell/shell.qml"
text = shell_qml.read_text(encoding="utf-8")

RESERVED = {"show", "call", "list"}
handlers: dict[str, set[str]] = {}
errors: list[str] = []

block_start_re = re.compile(r"\bIpcHandler\s*\{")
target_re = re.compile(r'target:\s*"([^"]+)"')
fn_re = re.compile(r"\bfunction\s+([A-Za-z_][A-Za-z0-9_]*)\s*\(")

for m in block_start_re.finditer(text):
    depth = 1
    i = m.end()
    while i < len(text) and depth > 0:
        if text[i] == "{":
            depth += 1
        elif text[i] == "}":
            depth -= 1
        i += 1
    body = text[m.end():i - 1]
    tm = target_re.search(body)
    if not tm:
        errors.append("IpcHandler block missing target in shell.qml")
        continue
    target = tm.group(1)
    fns = set(fn_re.findall(body))
    for fn in sorted(fns & RESERVED):
        errors.append(
            f"IpcHandler target '{target}' defines reserved function '{fn}' "
            f"(collides with `qs ipc {fn}`)"
        )
    handlers.setdefault(target, set()).update(fns)

call_re = re.compile(r"\bqs\s+ipc\s+call\s+([A-Za-z_][A-Za-z0-9_-]*)\s+([A-Za-z_][A-Za-z0-9_-]*)")
scan_dirs = ["hypr", "quickshell", "script"]
for d in scan_dirs:
    base = root / d
    if not base.exists():
        continue
    for p in base.rglob("*"):
        if not p.is_file():
            continue
        if p.suffix not in {".sh", ".qml", ".lua", ".conf", ".py"}:
            continue
        content = p.read_text(encoding="utf-8", errors="ignore")
        for lineno, line in enumerate(content.splitlines(), 1):
            for cm in call_re.finditer(line):
                t, fn = cm.group(1), cm.group(2)
                if t not in handlers:
                    errors.append(f"{p.relative_to(root)}:{lineno}: unknown qs ipc target '{t}'")
                elif fn not in handlers[t]:
                    errors.append(
                        f"{p.relative_to(root)}:{lineno}: unknown qs ipc function '{t}.{fn}'"
                    )

if errors:
    for err in errors:
        print(f"ERROR: {err}", file=sys.stderr)
    sys.exit(1)
PY
then
  fail=1
fi

echo "==> Omarchy-free check"
if grep -rnE 'omarchy-|/usr/share/omarchy|\.local/state/omarchy' \
  hypr quickshell script zsh ghostty starship theme chrome 2>/dev/null; then
  echo "ERROR: Found forbidden Omarchy reference in stowed configs." >&2
  fail=1
fi

if (( fail != 0 )); then
  exit 1
fi

echo "All checks passed."
