# FreeWhisper — voice typing for Omarchy

[![FreeWhisper demo](preview.png)](assets/demo.mp4)

▶ [Watch the 11-second demo](assets/demo.mp4)

A floating voice-typing overlay for Omarchy/Hyprland: press
**SUPER+H**, speak, press **Enter** — and the transcription is typed at your
cursor.

## Why

Paid dictation apps put a price or a limit on your voice: subscriptions,
monthly minute caps, "pro" tiers. FreeWhisper has neither.

- **Free, unlimited, forever.** No account, no subscription, no minute or
  word limits, no paywall — ever.
- **100% local.** Audio is transcribed on your machine with
  [whisper.cpp](https://github.com/ggml-org/whisper.cpp). Nothing is uploaded,
  nothing is tracked, it works offline, and it works on a plane.
- **Yours.** One small script and one shell plugin. Read every line, change
  anything, no license key required.

## How it works

1. `SUPER+H` starts recording instantly — the floating card appears at the
   bottom of your screen already listening, with a live waveform driven by
   PipeWire.
2. **Enter** (or `SUPER+H`, or the round stop button) finishes. The clip is
   transcribed offline with `whisper-cli`, and the text is typed into the
   window that had focus (the overlay never takes keyboard focus).
3. **Escape** cancels and discards the audio.
4. The transcript also lands on your clipboard as a backup paste target.

While recording, Hyprland sits in a `dictate` submap so Enter stops instead
of reaching your app; the submap releases the moment you stop, cancel, or
hit an error. If your microphone is muted, dictation refuses to record (it
never unmutes you) and tells you why.

First run downloads the `ggml-base.en.bin` speech model (~148 MB) once to
`~/.local/share/freewhisper/models/`. After that it's fully offline.

## Requirements

- [Omarchy](https://omarchy.org) with the shell running
- `whisper-cpp` (provides `whisper-cli`) — Arch: `sudo pacman -S whisper-cpp`
- `wtype`, `pw-record` + `pactl` (PipeWire/PulseAudio), `ffmpeg`, `wl-copy`,
  `jq`, `curl` — all standard on an Omarchy setup

## Install

```sh
git clone https://github.com/ax1g/freewhisper.git
cd freewhisper
./install.sh
```

`install.sh` copies the plugin to
`~/.config/omarchy/plugins/io.github.ax1g.freewhisper`, the helper to
`~/.local/bin/freewhisper`, enables the plugin, and adds the keybindings to
`~/.config/hypr/bindings.lua` if they aren't there yet.

Prefer manual? Copy `manifest.json`, `Dictation.qml`, `DictationModel.js`,
and `i18n/` to `~/.config/omarchy/plugins/io.github.ax1g.freewhisper/`, copy
`freewhisper` to `~/.local/bin/` (`chmod +x`), run
`omarchy plugin enable io.github.ax1g.freewhisper`, and add the bindings
below to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + H", "FreeWhisper voice typing", "freewhisper toggle")

hl.define_submap("dictate", function()
  o.bind("RETURN", "Stop dictation", "freewhisper toggle")
  o.bind("SUPER + H", "Stop dictation", "freewhisper toggle")
  o.bind("ESCAPE", "Cancel dictation", "freewhisper cancel")
end)
```

Then `hyprctl reload` (or restart Hyprland).

## Usage

| Keys | Action |
| --- | --- |
| `SUPER+H` | Start dictation |
| `Enter` while recording | Stop, transcribe, type at cursor |
| `SUPER+H` while recording | Same as Enter |
| `Escape` while recording | Cancel, discard audio |
| Stop button on the card | Same as Enter |

Preview every card state without touching the microphone:

```sh
freewhisper preview recording    # transcribing, preparing, done,
freewhisper preview transcribing # empty, error, close work too
freewhisper preview close
```

## Configuration

Environment variables (set them in your shell profile or the binding):

| Variable | Default | Meaning |
| --- | --- | --- |
| `FREEWHISPER_MODEL` | `~/.local/share/freewhisper/models/ggml-base.en.bin` | Whisper model file |
| `FREEWHISPER_LANGUAGE` | `en` | Recognition language |
| `FREEWHISPER_THREADS` | number of CPU threads | Whisper threads |

Want better accuracy? Drop in `ggml-small.en.bin` (~488 MB) or
`ggml-medium.en.bin` and point `FREEWHISPER_MODEL` at it — same unlimited,
local story, just slower and smarter.

## Removal

```sh
omarchy plugin disable io.github.ax1g.freewhisper
rm -rf ~/.config/omarchy/plugins/io.github.ax1g.freewhisper
rm -f ~/.local/bin/freewhisper
rm -rf ~/.local/share/freewhisper   # downloaded speech model (optional)
```

Then remove the `freewhisper toggle` / `freewhisper cancel` lines and the
`dictate` submap block from `~/.config/hypr/bindings.lua` and run
`hyprctl reload`. Nothing else on your system is touched.

## License

MIT — see [LICENSE](LICENSE). Take it, fork it, ship it. No paid tier will
ever exist for this code.
