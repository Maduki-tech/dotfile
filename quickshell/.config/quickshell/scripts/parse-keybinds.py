#!/usr/bin/env python3
"""Parse Hyprland keybindings from hyprland.lua (or hyprland.conf) into JSON."""

from __future__ import annotations

import json
import os
import re
from pathlib import Path
from typing import Any


KEY_LABELS = {
    "SUPER": "Super",
    "SHIFT": "Shift",
    "CTRL": "Ctrl",
    "CONTROL": "Ctrl",
    "ALT": "Alt",
    "RETURN": "Enter",
    "ENTER": "Enter",
    "SPACE": "Space",
    "ESCAPE": "Esc",
    "ESC": "Esc",
    "SLASH": "/",
    "QUESTION": "?",
    "PRINT": "Print",
    "LEFT": "←",
    "RIGHT": "→",
    "UP": "↑",
    "DOWN": "↓",
    "ISO_LEVEL3_SHIFT": "AltGr",
    "ALT_R": "Right Alt",
    "ALT_L": "Left Alt",
    "MOUSE:272": "Left Drag",
    "MOUSE:273": "Right Drag",
    "XF86AUDIORAISEVOLUME": "Vol +",
    "XF86AUDIOLOWERVOLUME": "Vol -",
    "XF86AUDIOMUTE": "Mute",
    "XF86AUDIOMICMUTE": "Mic Mute",
    "XF86AUDIOPLAY": "Play",
    "XF86AUDIOPAUSE": "Pause",
    "XF86AUDIONEXT": "Next Track",
    "XF86AUDIOPREV": "Prev Track",
    "XF86MONBRIGHTNESSUP": "Bright +",
    "XF86MONBRIGHTNESSDOWN": "Bright -",
    "SWITCH:ON:LID SWITCH": "Lid Close",
    "SWITCH:OFF:LID SWITCH": "Lid Open",
}

CATEGORY_ORDER = [
    "Apps & Shell",
    "Windows",
    "Navigation",
    "Workspaces",
    "Clipboard",
    "Media & Hardware",
    "Dictation",
    "Mouse & Gestures",
    "System",
]


def format_key_token(token: str) -> str:
    clean = token.strip()
    if not clean:
        return ""
    upper = clean.upper()
    if upper in KEY_LABELS:
        return KEY_LABELS[upper]
    if len(clean) == 1:
        return clean.upper()
    return clean


def split_keys(chord: str) -> list[str]:
    parts = [p.strip() for p in chord.split("+") if p.strip()]
    return [format_key_token(p) for p in parts if format_key_token(p)]


def infer_category(section: str, desc: str, cmd: str, keys: list[str]) -> str:
    s = section.lower()
    c = cmd.lower()
    d = desc.lower()

    if "superwhisper" in d or "dictation" in s or "superwhisper" in c:
        return "Dictation"
    if "gesture" in s or "mouse" in s or any("Drag" in k or "Swipe" in k for k in keys):
        return "Mouse & Gestures"
    if "clipboard" in c or "copy" in s or "paste" in s or "cliphist" in c:
        return "Clipboard"
    if "workspace" in s or "workspace" in d:
        return "Workspaces"
    if "focus" in s or "move window" in s:
        return "Navigation"
    if any(w in s for w in ("volume", "brightness", "media", "screenshot")) or any(
        w in c for w in ("wpctl", "brightnessctl", "media ", "grim", "slurp")
    ):
        return "Media & Hardware"
    if "lid" in s or "exit" in d or "laptop-display" in c:
        return "System"
    if any(w in d for w in ("window", "fullscreen", "floating")):
        return "Windows"
    return "Apps & Shell"


def describe_action(action: str, variables: dict[str, str]) -> tuple[str, str, str]:
    """Return (description, raw_command, extra_keywords)."""
    raw = action.strip()

    # hl.dsp.exec_cmd(...)
    m = re.match(r"^hl\.dsp\.exec_cmd\((.+)\)$", raw)
    if m:
        inner = m.group(1).strip()
        cmd = resolve_lua_expr(inner, variables)
        return describe_command(cmd)

    # hl.dsp.window.*
    if raw.startswith("hl.dsp.window.close"):
        return "Close active window", "window.close", "kill quit"
    if raw.startswith("hl.dsp.window.fullscreen"):
        return "Toggle fullscreen", "window.fullscreen", "maximize"
    if raw.startswith("hl.dsp.window.float"):
        return "Toggle floating window", "window.float", "tile"
    if raw.startswith("hl.dsp.window.drag"):
        return "Drag window to move", "window.drag", "mouse move"
    if raw.startswith("hl.dsp.window.resize"):
        return "Drag window to resize", "window.resize", "mouse size"

    m = re.search(r'hl\.dsp\.window\.move\(\{\s*direction\s*=\s*"(\w+)"', raw)
    if m:
        d = m.group(1)
        return f"Move window {d}", f"window.move {d}", "swap tile"

    m = re.search(r'hl\.dsp\.focus\(\{\s*direction\s*=\s*"(\w+)"', raw)
    if m:
        d = m.group(1)
        return f"Focus window {d}", f"focus {d}", "navigate vim"

    if raw.startswith("hl.dsp.exit"):
        return "Exit Hyprland session", "exit", "logout quit"

    # send_shortcut
    m = re.search(r'hl\.dsp\.send_shortcut\(\{\s*mods\s*=\s*"([^"]+)"\s*,\s*key\s*=\s*"([^"]+)"', raw)
    if m:
        mods, key = m.group(1), m.group(2)
        if mods == "CTRL" and key == "Insert":
            return "Universal copy", "CTRL+Insert", "clipboard yank"
        if mods == "SHIFT" and key == "Insert":
            return "Universal paste", "SHIFT+Insert", "clipboard"
        if mods == "CTRL" and key == "X":
            return "Universal cut", "CTRL+X", "clipboard"
        return f"Send {mods}+{key}", f"{mods}+{key}", "shortcut"

    return raw, raw, ""


def describe_command(cmd: str) -> tuple[str, str, str]:
    c = cmd.strip()
    known = {
        "ghostty": ("Open terminal (Ghostty)", "terminal shell console"),
        "google-chrome-stable": ("Open browser (Chrome)", "web internet"),
        "herdr-app": ("Open Herdr", "app agents"),
        "qs ipc call launcher toggle": ("Toggle app launcher", "search apps run"),
        "qs ipc call dashboard toggle": ("Toggle dashboard", "quick settings panel"),
        "qs ipc call notifications toggle": ("Toggle notifications", "alerts dnd history"),
        "qs ipc call media toggle": ("Toggle media player", "music audio mpris"),
        "qs ipc call session toggle": ("Toggle session menu", "power lock reboot shutdown logout"),
        "qs ipc call wallpaper toggle": ("Toggle wallpaper picker", "background theme"),
        "qs ipc call clipboard toggle": ("Toggle clipboard history", "cliphist paste copy"),
        "qs ipc call keybinds toggle": ("Toggle keybind cheatsheet", "shortcuts help keys"),
        "qs ipc call skills toggle": ("Toggle skills cheatsheet", "skills agents help docs nvim"),
        "qs ipc call media playPause": ("Play / pause media", "music audio"),
        "qs ipc call media next": ("Next media track", "music skip"),
        "qs ipc call media previous": ("Previous media track", "music back"),
    }
    if c in known:
        desc, kw = known[c]
        return desc, c, kw

    if "wallpaper.sh next" in c:
        return "Next wallpaper", c, "background cycle"
    if ("grim" in c and "slurp" in c) or "screenshot.sh" in c:
        return "Screenshot region (copy + preview)", c, "capture snip screen edit satty"
    if "wpctl set-volume" in c and "+" in c:
        return "Raise volume (+5%)", c, "audio sound speaker"
    if "wpctl set-volume" in c and "-" in c:
        return "Lower volume (-5%)", c, "audio sound speaker"
    if "wpctl set-mute" in c and "AUDIO_SINK" in c:
        return "Toggle audio mute", c, "sound speaker"
    if "wpctl set-mute" in c and "AUDIO_SOURCE" in c:
        return "Toggle microphone mute", c, "mic input"
    if "brightnessctl" in c and "+" in c:
        return "Increase screen brightness (+5%)", c, "backlight display"
    if "brightnessctl" in c and "-" in c:
        return "Decrease screen brightness (-5%)", c, "backlight display"
    if "laptop-display.sh" in c:
        return "Sync laptop display (clamshell)", c, "monitor lid dock"

    return c, c, ""


def resolve_lua_expr(expr: str, variables: dict[str, str]) -> str:
    """Resolve simple Lua string literals, variable names, and `..` concatenations."""
    parts: list[str] = []
    # Split on `..` outside quotes
    tokens = re.split(r"\s*\.\.\s*", expr.strip())
    for tok in tokens:
        tok = tok.strip()
        if (tok.startswith('"') and tok.endswith('"')) or (tok.startswith("'") and tok.endswith("'")):
            parts.append(tok[1:-1])
        elif tok in variables:
            parts.append(variables[tok])
        else:
            parts.append(tok)
    return "".join(parts)


def extract_balanced_args(text: str, start_idx: int) -> tuple[str, int]:
    """Given index of '(' return (inside_text, end_index_after_close_paren)."""
    depth = 0
    in_str: str | None = None
    escape = False
    i = start_idx
    n = len(text)
    while i < n:
        ch = text[i]
        if in_str:
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == in_str:
                in_str = None
        else:
            if ch in ('"', "'"):
                in_str = ch
            elif ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
                if depth == 0:
                    return text[start_idx + 1 : i], i + 1
        i += 1
    return text[start_idx + 1 :], n


def split_top_level_commas(arg_str: str) -> list[str]:
    parts: list[str] = []
    buf: list[str] = []
    depth_paren = 0
    depth_brace = 0
    in_str: str | None = None
    escape = False
    for ch in arg_str:
        if in_str:
            buf.append(ch)
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == in_str:
                in_str = None
            continue
        if ch in ('"', "'"):
            in_str = ch
            buf.append(ch)
        elif ch == "(":
            depth_paren += 1
            buf.append(ch)
        elif ch == ")":
            depth_paren -= 1
            buf.append(ch)
        elif ch == "{":
            depth_brace += 1
            buf.append(ch)
        elif ch == "}":
            depth_brace -= 1
            buf.append(ch)
        elif ch == "," and depth_paren == 0 and depth_brace == 0:
            parts.append("".join(buf).strip())
            buf = []
        else:
            buf.append(ch)
    if buf:
        parts.append("".join(buf).strip())
    return parts


def parse_hyprland_lua(path: Path) -> list[dict[str, Any]]:
    content = path.read_text(encoding="utf-8", errors="replace")
    variables: dict[str, str] = {}

    for m in re.finditer(r'^\s*local\s+(\w+)\s*=\s*"([^"]*)"', content, re.M):
        variables[m.group(1)] = m.group(2)
    for m in re.finditer(r"^\s*local\s+(\w+)\s*=\s*'([^']*)'", content, re.M):
        variables[m.group(1)] = m.group(2)
    for m in re.finditer(r"^\s*local\s+(\w+)\s*=\s*(\d+)\s*$", content, re.M):
        variables[m.group(1)] = m.group(2)

    bindings: list[dict[str, Any]] = []
    lines = content.splitlines()
    current_section = ""

    # Track line offsets so we can know the active section comment for any match
    line_sections: list[str] = []
    for line in lines:
        stripped = line.strip()
        if stripped.startswith("--"):
            comment = stripped.lstrip("-").strip()
            if comment and not comment.startswith("Standalone") and len(comment) < 80:
                current_section = comment
        line_sections.append(current_section)

    def section_at(char_idx: int) -> str:
        line_no = content.count("\n", 0, char_idx)
        return line_sections[min(line_no, len(line_sections) - 1)] if line_sections else ""

    # 1. Gestures
    for m in re.finditer(r"hl\.gesture\s*\(", content):
        body, _ = extract_balanced_args(content, m.end() - 1)
        fm = re.search(r"fingers\s*=\s*(\d+)", body)
        dm = re.search(r'direction\s*=\s*"(\w+)"', body)
        if fm and dm:
            fingers = fm.group(1)
            direction = dm.group(1).capitalize()
            key_label = f"{fingers}-Finger Swipe {direction}"
            desc = (
                "Next workspace on active monitor"
                if direction == "Left"
                else "Previous workspace on active monitor"
            )
            bindings.append(
                {
                    "keys": [key_label],
                    "combo": key_label,
                    "description": desc,
                    "command": f"gesture {fingers} {direction.lower()}",
                    "category": "Mouse & Gestures",
                    "keywords": "touchpad trackpad swipe workspace cycle",
                }
            )

    # 2. Direct hl.bind(...) calls
    for m in re.finditer(r"hl\.bind\s*\(", content):
        arg_str, _ = extract_balanced_args(content, m.end() - 1)
        args = split_top_level_commas(arg_str)
        if len(args) < 2:
            continue
        chord_expr, action_expr = args[0], args[1]
        opts_expr = args[2] if len(args) >= 3 else ""

        # Skip loop-generated workspace bindings here; handle cleanly below
        if "slot" in chord_expr and "focusMonitorSlot" in action_expr:
            ws_count = variables.get("workspacesPerMonitor", "5")
            mod_label = format_key_token(variables.get("mod", "SUPER"))
            bindings.append(
                {
                    "keys": [mod_label, f"1..{ws_count}"],
                    "combo": f"{mod_label} + 1..{ws_count}",
                    "description": f"Switch to workspace 1-{ws_count} on active monitor",
                    "command": "focusMonitorSlot(1..5)",
                    "category": "Workspaces",
                    "keywords": "1 2 3 4 5 monitor switch slot",
                }
            )
            continue
        if "slot" in chord_expr and "moveWindowToMonitorSlot" in action_expr:
            ws_count = variables.get("workspacesPerMonitor", "5")
            mod_label = format_key_token(variables.get("mod", "SUPER"))
            bindings.append(
                {
                    "keys": [mod_label, "Shift", f"1..{ws_count}"],
                    "combo": f"{mod_label} + Shift + 1..{ws_count}",
                    "description": f"Move window to workspace 1-{ws_count} on active monitor",
                    "command": "moveWindowToMonitorSlot(1..5)",
                    "category": "Workspaces",
                    "keywords": "1 2 3 4 5 monitor send move slot",
                }
            )
            continue

        chord = resolve_lua_expr(chord_expr, variables)
        keys = split_keys(chord)
        if not keys:
            continue

        section = section_at(m.start())
        desc_override = ""
        dm = re.search(r'description\s*=\s*["\']([^"\']+)["\']', opts_expr)
        if dm:
            desc_override = dm.group(1)

        desc, cmd, kw = describe_action(action_expr, variables)
        if desc_override:
            desc = desc_override

        # Hide noisy hardware lid switch? Keep it under System so it's searchable.
        cat = infer_category(section, desc, cmd, keys)
        bindings.append(
            {
                "keys": keys,
                "combo": " + ".join(keys),
                "description": desc,
                "command": cmd,
                "category": cat,
                "keywords": kw,
            }
        )

    # 3. Extra sourced files (superwhisper-altgr.lua, bindings.lua -> shortcuts.lua)
    home = Path.home()
    extra_files = [
        home / ".config/hypr/superwhisper-altgr.lua",
        home / ".config/hypr/bindings.lua",
    ]
    seen_files: set[Path] = set()

    def parse_extra_lua(extra: Path) -> None:
        try:
            resolved = extra.resolve()
        except OSError:
            return
        if resolved in seen_files or not resolved.is_file():
            return
        seen_files.add(resolved)
        text = resolved.read_text(encoding="utf-8", errors="replace")

        # Follow dofile("...")
        for dm in re.finditer(r'dofile\(\s*["\']([^"\']+)["\']\s*\)', text):
            parse_extra_lua(Path(os.path.expanduser(dm.group(1))))

        # Direct hl.bind("ISO_Level3_Shift", ..., { description = "..." })
        for bm in re.finditer(r'hl\.bind\(\s*["\']([^"\']+)["\']', text):
            arg_str, _ = extract_balanced_args(text, bm.start() + len("hl.bind"))
            args = split_top_level_commas(arg_str)
            opts = args[2] if len(args) >= 3 else ""
            dmatch = re.search(r'description\s*=\s*["\']([^"\']+)["\']', opts)
            if not dmatch:
                continue
            keys = split_keys(bm.group(1))
            desc = dmatch.group(1)
            bindings.append(
                {
                    "keys": keys,
                    "combo": " + ".join(keys),
                    "description": desc,
                    "command": "superwhisper",
                    "category": "Dictation",
                    "keywords": "voice speech push to talk superwhisper altgr",
                }
            )

        # Superwhisper helper calls: bind("hold", "ALT+Alt_R", true, false)
        for sm in re.finditer(r'^\s*bind\(\s*"([^"]+)"\s*,\s*"([^"]+)"', text, re.M):
            action_id, chord = sm.group(1), sm.group(2)
            keys = split_keys(chord)
            # Normalize "Alt + Right Alt" -> "Right Alt"
            if keys == ["Alt", "Right Alt"]:
                keys = ["Right Alt"]
            label_map = {
                "hold": "Superwhisper: push-to-talk (hold)",
                "cancel": "Superwhisper: cancel dictation",
                "toggle": "Superwhisper: toggle dictation",
            }
            desc = label_map.get(action_id, f"Superwhisper: {action_id}")
            bindings.append(
                {
                    "keys": keys,
                    "combo": " + ".join(keys),
                    "description": desc,
                    "command": f"superwhisper {action_id}",
                    "category": "Dictation",
                    "keywords": "voice speech push to talk superwhisper",
                }
            )

    for ef in extra_files:
        parse_extra_lua(ef)

    return bindings


def parse_hyprland_conf(path: Path) -> list[dict[str, Any]]:
    content = path.read_text(encoding="utf-8", errors="replace")
    variables: dict[str, str] = {}
    bindings: list[dict[str, Any]] = []
    current_section = ""

    for raw_line in content.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        if line.startswith("#"):
            comment = line.lstrip("#").strip()
            if comment and len(comment) < 80:
                current_section = comment
            continue

        vm = re.match(r"^\$(\w+)\s*=\s*(.+)$", line)
        if vm:
            variables[vm.group(1)] = vm.group(2).strip()
            continue

        bm = re.match(r"^bind[a-z]*\s*=\s*(.+)$", line)
        if not bm:
            continue
        parts = [p.strip() for p in bm.group(1).split(",", 3)]
        if len(parts) < 3:
            continue
        mods, key, dispatcher = parts[0], parts[1], parts[2]
        arg = parts[3] if len(parts) > 3 else ""

        def subst(val: str) -> str:
            for k, v in variables.items():
                val = val.replace(f"${k}", v)
            return val

        mods = subst(mods)
        key = subst(key)
        arg = subst(arg)

        key_tokens = [format_key_token(t) for t in mods.split() if t.strip()]
        kfmt = format_key_token(key)
        if kfmt:
            key_tokens.append(kfmt)
        if not key_tokens:
            continue

        if dispatcher == "exec":
            desc, cmd, kw = describe_command(arg)
        elif dispatcher == "killactive":
            desc, cmd, kw = "Close active window", "killactive", "quit close"
        elif dispatcher == "fullscreen":
            desc, cmd, kw = "Toggle fullscreen", "fullscreen", "maximize"
        elif dispatcher == "togglefloating":
            desc, cmd, kw = "Toggle floating window", "togglefloating", "tile"
        elif dispatcher == "movefocus":
            dmap = {"l": "left", "r": "right", "u": "up", "d": "down"}
            d = dmap.get(arg, arg)
            desc, cmd, kw = f"Focus window {d}", f"movefocus {arg}", "navigate"
        elif dispatcher == "movewindow":
            dmap = {"l": "left", "r": "right", "u": "up", "d": "down"}
            if arg in dmap:
                desc, cmd, kw = f"Move window {dmap[arg]}", f"movewindow {arg}", "swap"
            else:
                desc, cmd, kw = "Drag window to move", "movewindow", "mouse"
        elif dispatcher == "resizewindow":
            desc, cmd, kw = "Drag window to resize", "resizewindow", "mouse"
        elif dispatcher == "workspace":
            desc, cmd, kw = f"Switch to workspace {arg}", f"workspace {arg}", "workspace"
        elif dispatcher == "movetoworkspace":
            desc, cmd, kw = f"Move window to workspace {arg}", f"movetoworkspace {arg}", "workspace"
        elif dispatcher == "exit":
            desc, cmd, kw = "Exit Hyprland session", "exit", "logout"
        else:
            desc, cmd, kw = f"{dispatcher} {arg}".strip(), f"{dispatcher} {arg}".strip(), ""

        cat = infer_category(current_section, desc, cmd, key_tokens)
        bindings.append(
            {
                "keys": key_tokens,
                "combo": " + ".join(key_tokens),
                "description": desc,
                "command": cmd,
                "category": cat,
                "keywords": kw,
            }
        )

    return bindings


def main() -> None:
    hypr_dir = Path.home() / ".config/hypr"
    lua_path = hypr_dir / "hyprland.lua"
    conf_path = hypr_dir / "hyprland.conf"

    if lua_path.is_file():
        source = "hyprland.lua"
        bindings = parse_hyprland_lua(lua_path)
    elif conf_path.is_file():
        source = "hyprland.conf"
        bindings = parse_hyprland_conf(conf_path)
    else:
        source = ""
        bindings = []

    # Deduplicate by (combo, description) preserving order
    deduped: list[dict[str, Any]] = []
    seen: set[tuple[str, str]] = set()
    for b in bindings:
        sig = (b["combo"], b["description"])
        if sig not in seen:
            seen.add(sig)
            deduped.append(b)

    # Order bindings by category order, keeping original order within each category
    cat_rank = {c: i for i, c in enumerate(CATEGORY_ORDER)}
    deduped.sort(key=lambda b: cat_rank.get(b["category"], 99))

    present_cats = ["All"] + [
        c for c in CATEGORY_ORDER if any(b["category"] == c for b in deduped)
    ]

    print(
        json.dumps(
            {
                "source": source,
                "categories": present_cats,
                "bindings": deduped,
            },
            ensure_ascii=False,
        )
    )


if __name__ == "__main__":
    main()
