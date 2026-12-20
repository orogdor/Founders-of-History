#!/usr/bin/env bash
# Produce a standalone asset pack without importing the rest of the game.
set -euo pipefail
tool_dir="$(cd "$(dirname "$0")" && pwd)"
out="${1:?Pass an empty output directory}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
if [[ -n "$(ls -A "$out")" ]]; then
    echo "Choose an empty directory for the new pack." >&2
    exit 2
fi
project="$out/stage"
mkdir -p "$project/assets/town_life/icons" "$out/source"
printf 'config_version=5\n' >"$project/project.godot"
cp "$tool_dir/bake.gd" "$tool_dir/cards.gd" "$tool_dir/sounds.gd" "$project/"
export PYTHONDONTWRITEBYTECODE=1
blender -b --factory-startup --python-exit-code 1 --python "$tool_dir/civic.py" -- "$out/source"
godot --headless --path "$project" -s res://bake.gd -- "$out/source"
export OUT="$project/assets/town_life/icons"
godot --path "$project" --audio-driver Dummy --rendering-method gl_compatibility \
    --rendering-driver opengl3 --resolution 540x492 --disable-vsync -s res://cards.gd
test "$(find "$project/assets/town_life" -maxdepth 1 -name '*.res' -size +0c | wc -l)" -eq 123
test "$(find "$OUT" -name '*.webp' -size +0c | wc -l)" -eq 70
godot --headless --path "$project" -s res://sounds.gd
test "$(find "$project/assets/town_life/sound" -name '*.res' -size +0c | wc -l)" -eq 13
mv "$project/assets" "$out/assets"
echo "The meshes and cards are in $out/assets. Open $out/source/Commons.blend to inspect the models."
