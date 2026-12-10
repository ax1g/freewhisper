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

Every transcript is typed at the cursor **and auto-copied to the
clipboard**, so it stays in clipboard history: paste it later, or recover
it if typing ever misses. Audio never leaves your machine; the speech
model (~148 MB) downloads once on first run to
`~/.local/share/freewhisper/models/`.

Preview card states without the mic: `freewhisper preview done`
(also `recording`, `transcribing`, `preparing`, `empty`, `error`, `close`).

## Config

Environment variables: `FREEWHISPER_MODEL` (model file),
`FREEWHISPER_LANGUAGE` (default `en`), `FREEWHISPER_THREADS` (default: all
cores). For better accuracy, point `FREEWHISPER_MODEL` at a larger model
such as `ggml-small.en.bin`.

## Removal

```sh
omarchy plugin disable io.github.ax1g.freewhisper
rm -rf ~/.config/omarchy/plugins/io.github.ax1g.freewhisper ~/.local/share/freewhisper
rm -f ~/.local/bin/freewhisper
```

Remove the `freewhisper` bindings and the `dictate` submap from
`~/.config/hypr/bindings.lua`, then run `hyprctl reload`.

## License

MIT. See [LICENSE](LICENSE).
