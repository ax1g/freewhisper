# FreeWhisper

![FreeWhisper demo](assets/demo.gif)

Voice typing for Omarchy: **SUPER+H**, speak, **Enter** — text is typed at
your cursor. Free, unlimited, and 100% local via
[whisper.cpp](https://github.com/ggml-org/whisper.cpp). No paid app, no
limits, no cloud.

## Install

Requires Omarchy and `whisper-cpp` (standard Omarchy tools `wtype`,
`pw-record`, `pactl`, `ffmpeg`, `wl-copy`, `jq`, `curl` assumed):

```sh
sudo pacman -S whisper-cpp
git clone https://github.com/ax1g/freewhisper.git
cd freewhisper && ./install.sh
```

`install.sh` installs the `io.github.ax1g.freewhisper` plugin and the
`freewhisper` helper, enables the plugin, and adds the keybindings to
`~/.config/hypr/bindings.lua` if missing.

## Use

| Keys | Action |
| --- | --- |
| `SUPER+H` | Start dictation |
| `Enter` | Stop, transcribe, type at cursor |
| `Escape` | Cancel and discard |

Transcripts are typed at the cursor and are **not** copied to the
clipboard by default. Enable “Clipboard history” in the bar menu
(FreeWhisper waveform icon) if you want them kept in clipboard history. Recordings, transcripts, and overlay state stay in a
private per-user runtime directory, and the displayed transcript clears
when the session locks. Audio never leaves your machine; the speech model
downloads once on first run to `~/.local/share/freewhisper/models/`.

Preview card states without the mic: `freewhisper preview done`
(also `recording`, `transcribing`, `preparing`, `empty`, `error`, `close`).

## Config

Click the FreeWhisper waveform icon in the bar for the menu:
**Clipboard history** copy on/off (default off), **Model** — Base
(~148 MB, default) or Small (~488 MB, better accuracy, slower) — and
**Typing**: `argv` (default, reliable) or `stdin` (keeps text out of
process arguments, but may drop letters). Managed downloads are pinned to an exact
whisper.cpp revision and SHA-256 verified before use, and cached files are
re-verified on every start.

Environment variables override settings: `FREEWHISPER_CLIPBOARD=on|off`,
`FREEWHISPER_TYPING=argv|stdin`,
`FREEWHISPER_LANGUAGE` (default `en`), `FREEWHISPER_THREADS` (default: all
cores), and `FREEWHISPER_MODEL` (path to your own model file; user-managed,
so not digest-verified).

## Removal

```sh
omarchy plugin disable io.github.ax1g.freewhisper
rm -rf ~/.config/omarchy/plugins/io.github.ax1g.freewhisper ~/.local/share/freewhisper
rm -rf ~/.config/freewhisper   # settings (optional)
rm -f ~/.local/bin/freewhisper
```

Remove the `freewhisper` bindings and the `dictate` submap from
`~/.config/hypr/bindings.lua`, then run `hyprctl reload`.

## License

MIT. See [LICENSE](LICENSE).
