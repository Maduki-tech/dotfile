---
name: filmcraft
description: Drive FilmCraft headlessly via filmcraft-cli or live via MCP and bridge mode to assemble video timelines, cut silences, import media, inspect sequences, and export 16:9 YouTube videos and 9:16 vertical Shorts. Use for any timeline or video editing task with FilmCraft.
---

# FilmCraft

Use `filmcraft-cli` in `~/.local/bin/` headlessly by default. Launch the desktop app `filmcraft --control <port>` only when the user wants to watch or tweak in the GUI.

## Discover commands and inspect state

Query the live command catalog and project state before running edits:

```bash
filmcraft-cli commands
filmcraft-cli commands export --json
filmcraft-cli describe file.exportMedia
filmcraft-cli inspect
```

## Headless CLI workflow

Run a single command or a JSONL script of commands in order:

```bash
filmcraft-cli --project edit/main.fcproj import raw/take1.mkv
filmcraft-cli --project edit/main.fcproj exec edit.undo
filmcraft-cli --project edit/main.fcproj run edit/steps.jsonl
```

In a JSONL script, put one `{"id": "...", "params": {...}}` object per line. Lines starting with `#` are comments. `file.exportMedia` waits for completion unless `"wait": false` is set.

Export the active sequence directly:

```bash
filmcraft-cli --project edit/main.fcproj export --list-presets
filmcraft-cli --project edit/main.fcproj export export/main.mp4 --range entire
```

Always pass `--range entire` when exporting full timelines so stray In/Out marks do not truncate the export to a single frame.

## MCP and live bridge mode

Headless MCP:

```bash
filmcraft-cli mcp --project edit/main.fcproj
```

Bridge mode against a running desktop window:

```bash
export FILMCRAFT_CONTROL_TOKEN="$(python3 -c 'import secrets; print(secrets.token_hex(32))')"
filmcraft --control 9886 edit/main.fcproj &
filmcraft-cli mcp --bridge 127.0.0.1:9886
```

Core MCP loop: call `doc_inspect` or `sequence_inspect` to get clip and track IDs, run edits with `command_run` or `command_batch`, verify frames with `render_frame`, and revert mistakes with `edit.undo`.

## Gotchas

- New project: `filmcraft-cli exec file.newProject '{"name":"x"}'` then `exec file.saveAs '{"path":"edit/x.fcproj"}'`. Import with `file.import` inside a `run` script; the `import` subcommand does not persist into the project.
- `timeline.place` `sourceIn`/`duration` as `{"frame":n}` count in the clip's own rate (a WAV is 24fps), so audio drifts. Pass `{"seconds":x}`.
- Item and sequence IDs change on every rebuild. Resolve them by name from `inspect project` (`root.children[].item`).
- Media paths are stored relative to the `.fcproj`. A copy elsewhere renders "MEDIA NOT FOUND"; render and export from the project's own folder.
- Effects appended with `effects.apply` take indices from 3 up (0 to 2 are motion, opacity, time_remap). Keyframe with `effects.setParam` `"time":ticks,"keyframe":true`; 254016000000 ticks per second.
- `export --settings` rejects `loudnessLufs`. Set loudness in SoundCraft before the edit.
- Exports take about 1.4x realtime for 1080p60 and 0.3x with `--scale 0.5 --quality 60` drafts.

## YouTube project defaults

- Main timeline: 1920x1080, 60fps, 16:9, exported to `export/main.mp4`.
- Vertical Shorts: 1080x1920, 9:16, 20 to 60 seconds, no burned-in captions, exported to `export/shorts/short-01.mp4` and up.
- Save `.fcproj` files inside the project's `edit/` folder.
