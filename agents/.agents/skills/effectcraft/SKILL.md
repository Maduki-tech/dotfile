---
name: effectcraft
description: Drive EffectCraft headlessly via effectcraft-cli or live via MCP and bridge mode to build motion graphics, lower thirds, callouts, animated text, and transparent overlays. Use for any After Effects-style compositing or motion graphics task with EffectCraft.
---

# EffectCraft

Use `effectcraft-cli` in `~/.local/bin/` headlessly by default. Launch the desktop app `effectcraft --control <port>` only when the user wants visual inspection or manual keyframe tweaking.

## Discover commands and inspect compositions

Query available commands, layer properties, and state before modifying a comp:

```bash
effectcraft-cli commands --json
effectcraft-cli commands --filter layer
effectcraft-cli info --json
effectcraft-cli props "Main Comp" "#1" --flat
```

Layer references accept a numeric ID, a 1-based stack index like `"#1"`, or the layer name. Comp references accept an ID or name and default to the active comp.

## Headless CLI workflow

Run one command, a batch of commands, or read and write properties directly:

```bash
effectcraft-cli exec comp.new --params '{"name":"LowerThird","width":1920,"height":1080,"fps":60,"duration":5}'
effectcraft-cli set "LowerThird" "#1" "transform/opacity" 100
effectcraft-cli run --commands graphics/steps.jsonl
```

For `run --commands`, pass a JSON array or JSONL file where each item is `{"command": "ID", "params": {...}}`.

Render a single frame for visual verification, or render the full overlay clip:

```bash
effectcraft-cli render-frame --comp "LowerThird" --time 1.5 --out graphics/preview.png --transparent
effectcraft-cli render --comp "LowerThird" --out graphics/lower-third.mov --channels rgba --fps 60 --quality best
```

## MCP and live bridge mode

Headless MCP with automatic checkpoints across restarts:

```bash
effectcraft-cli mcp --project graphics/overlays.ecproj --autosave
```

Add `--gpu` when GPU compositing is needed. Bridge mode connects to a live desktop app:

```bash
effectcraft --control 9877 graphics/overlays.ecproj &
effectcraft-cli mcp --bridge 9877
```

Key MCP tools:
- `get_project`, `get_comp`, `get_layer`, and `get_property` to inspect paths like `transform/position` or `effects/#1/blurriness`.
- `set_property` and `add_keyframe` with `timeBase: "comp"` when placing keyframes in composition seconds instead of layer seconds.
- `run_script` to execute After Effects-style JavaScript against `app.project` and `comp.layers`.
- `render_frame` with `times: [0.5, 1.5, 2.5]` to inspect a single contact-sheet PNG across multiple timestamps.

## YouTube motion graphics defaults

- Match the main timeline at 1920x1080 60fps, or 1080x1920 for vertical Shorts.
- Render transparent overlays with `--channels rgba` into `graphics/` before importing into FilmCraft.
- Follow colors and fonts from `BRAND.md`.
