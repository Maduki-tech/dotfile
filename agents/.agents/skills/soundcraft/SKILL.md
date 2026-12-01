---
name: soundcraft
description: Drive SoundCraft headlessly via soundcraft-cli or live via MCP and bridge mode to clean voice tracks, apply EQ, compression, de-essing, and gating, mix background music, and bounce mastered audio. Use for any voice cleanup or audio mixing task with SoundCraft.
---

# SoundCraft

Use `soundcraft-cli` in `~/.local/bin/` headlessly by default. Launch the desktop app `soundcraft --control <port>` only when the user wants to listen and tweak mixes visually.

## Discover commands and built-in plugins

Query the installed binary for exact command IDs, schemas, and plugin names:

```bash
soundcraft-cli commands
soundcraft-cli commands --json --compact
soundcraft-cli describe file.bounce_mix
soundcraft-cli plugins
soundcraft-cli info path/to/audio.wav
```

Built-in voice cleanup plugins include `expander_gate`, `eq_7band`, `de_esser`, `compressor`, `channel_strip`, `maximizer`, and `gain`.

## Headless CLI workflow

Convert, resample, or normalize audio files directly:

```bash
soundcraft-cli convert audio/mic-raw.wav audio/mic-48k.wav --rate 48000 --bit-depth 24
```

Run engine commands on a new or saved `.scraft` session and bounce the mix:

```bash
soundcraft-cli run \
  --in audio/mix.scraft \
  --cmd 'mix.volume={"track":"Music","db":-24}' \
  --save audio/mix-updated.scraft \
  --bounce audio/master.wav
```

Or run a multi-step script file with one `ID JSON` per line:

```bash
soundcraft-cli script audio/voice-chain.txt --save audio/mix.scraft --bounce audio/master.wav
```

Rules for `soundcraft-cli`:
- Output paths cannot match `--in` unless `--in-place` is passed for `--save`.
- `--bounce` and `--save` must never point to the same path.

## MCP and live bridge mode

Headless MCP with scoped directory roots:

```bash
soundcraft-cli mcp \
  --automation-read-root /home/david/videos \
  --automation-write-root /home/david/videos
```

For live Bridge mode, launch `soundcraft --control 7979 audio/mix.scraft` and call it via `soundcraft-cli app --port 7979` or `soundcraft-cli mcp --connect 7979`.

## Gotchas

- `file.import_audio` returns the new track id (2, 5, 8, ...), not 1, 2, 3. `mix.insert` and `mix.volume` need that `track`, or fail with "nothing is selected".
- Plugin parameter ids are listed nowhere; unknown ids error out. Known ones:
  - `expander_gate`: `threshold`, `ratio`, `range`, `attack`, `release`
  - `compressor`: `threshold`, `ratio`, `attack`, `release`, `makeup`
  - `maximizer`: `threshold`, `ceiling`, `release`
- Pass params inline: `mix.insert {"track":2,"slot":4,"plugin":"maximizer","params":{...}}`. The bounce result reports integrated LUFS; nudge the maximizer threshold to hit the target.

## YouTube audio defaults

- Extract Track 1 mic audio and Track 2 desktop audio separately from OBS MKV recordings with `ffmpeg`.
- Clean Track 1 voice in SoundCraft using gate, EQ, de-esser, and gentle compression targeting -14 LUFS integrated for YouTube.
- Keep background music from `/home/david/videos/assets/audio/music/` sitting around -28 to -24 dB below voice.
- Save `.scraft` sessions and bounced WAV masters in the project's `audio/` folder, and the command script that made them in `edit/` (git-tracked; `audio/` is wiped after publish).
