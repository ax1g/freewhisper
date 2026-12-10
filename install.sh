#!/usr/bin/env bash
# Install FreeWhisper: the Omarchy plugin + the freewhisper helper script.
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
plugin_dir="$HOME/.config/omarchy/plugins/io.github.ax1g.freewhisper"
bin_dir="$HOME/.local/bin"
bindings="$HOME/.config/hypr/bindings.lua"

mkdir -p "$plugin_dir" "$bin_dir"
cp "$repo_dir/manifest.json" "$repo_dir/Dictation.qml" "$repo_dir/DictationModel.js" "$plugin_dir/"
cp -r "$repo_dir/i18n" "$plugin_dir/"
install -m 0755 "$repo_dir/freewhisper" "$bin_dir/freewhisper"
echo "Installed plugin to $plugin_dir"
echo "Installed helper to $bin_dir/freewhisper"

if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin enable io.github.ax1g.freewhisper || echo "warning: could not enable plugin (is the shell running?)"
else
  echo "warning: omarchy CLI not found; enable io.github.ax1g.freewhisper manually"
fi

snippet='o.bind("SUPER + H", "FreeWhisper voice typing", "freewhisper toggle")

hl.define_submap("dictate", function()
  o.bind("RETURN", "Stop dictation", "freewhisper toggle")
  o.bind("SUPER + H", "Stop dictation", "freewhisper toggle")
  o.bind("ESCAPE", "Cancel dictation", "freewhisper cancel")
end)'

if [[ -f $bindings ]] && ! grep -q "freewhisper toggle" "$bindings"; then
  printf '\n-- FreeWhisper voice typing. Enter stops while recording, Escape cancels.\n%s\n' "$snippet" >>"$bindings"
  echo "Added SUPER+H bindings to $bindings"
  hyprctl reload >/dev/null 2>&1 && echo "Hyprland reloaded" || echo "Run: hyprctl reload"
elif [[ -f $bindings ]]; then
  echo "Bindings already present in $bindings"
else
  echo "No $bindings found; add these bindings yourself:"
  printf '%s\n' "$snippet"
fi

echo
echo "Requires whisper-cpp for transcription: sudo pacman -S whisper-cpp"
echo "Done. Press SUPER+H and speak."
