---
name: photocraft
description: Drive PhotoCraft headlessly via photocraft-cli or live via MCP and bridge mode to create and edit layered images, PSDs, .pcraft files, and YouTube thumbnails. Use when building thumbnails, compositing layers, adding text overlays, resizing, or converting images with PhotoCraft.
---

# PhotoCraft

Use `photocraft-cli` in `~/.local/bin/` headlessly by default. Launch the desktop app `photocraft` only when the user wants visual inspection or manual tweaks.

## Discover commands first

Never guess engine command IDs or parameter schemas. Query the installed binary directly:

```bash
photocraft-cli commands
photocraft-cli commands | grep -i text
photocraft-cli info path/to/file.pcraft
```

## Headless CLI workflow

Run a sequence of engine commands on an existing file or a new canvas and write the output:

```bash
photocraft-cli run \
  --new '{"width":1280,"height":720,"name":"thumbnail"}' \
  --cmd layer.new.layer --params '{"name":"Background"}' \
  --out export/thumbnail.png
```

Rules for `photocraft-cli run`:
- Pass either an input file or `--new <JSON>`, never both.
- Repeat `--cmd <ID>` paired with `--params <JSON>` in execution order.
- Save layered working files as `.pcraft` or `.psd`, and flat exports as `.png`, `.jpg`, or `.webp`.
- Never write `--out` to the input path unless you intentionally pass `--in-place`.

Convert formats directly without running commands:

```bash
photocraft-cli convert thumbnails/thumb.pcraft export/thumbnail.png
```

## MCP and live bridge mode

Headless MCP requires explicit read and write directory roots:

```bash
photocraft-cli mcp --headless \
  --automation-read-root /home/david/videos \
  --automation-write-root /home/david/videos
```

Rules for MCP roots:
- `--automation-read-root` may be repeated in priority order.
- `--automation-write-root` may be passed only once.
- Both roots must be existing absolute paths.

For live visual editing in Bridge mode, start the desktop app with `--control <port>` and pass root flags to the desktop app, not to `photocraft-cli mcp --bridge`.

## Gotchas

- `select.subject` on a webcam frame keeps wall patches next to raised arms. Subtract them with `select.rect` `"mode":"subtract"` before `select.refineEdge`, then `layer.new.layerViaCopy` and delete the Background layer for a transparent cutout.
- Thumbnail text: `Inter` with `"fontStyle":"Black"` is installed; add `layer.layerStyle.stroke` (black, 10px, outside) for readability.
- `file.placeEmbedded` with `"fit":false` and a `scale` %, then `edit.transform` `rotate` for tilted screenshots.

## YouTube thumbnail defaults

- Canvas size: 1280x720 PNG saved to `export/thumbnail.png`, layered master saved to `thumbnails/thumbnail.pcraft`.
- Keep text overlays to 2 to 4 large high-contrast words matching `BRAND.md`.
- Always inspect the rendered PNG after export to verify readability and framing.
