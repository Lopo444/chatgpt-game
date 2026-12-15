#!/usr/bin/env bash
# Validate existing outputs without rebuilding or saving any Blender source.
set -euo pipefail
cd "$(dirname "$0")/../.."

godot="${GODOT_BIN:-godot}"
blender="${BLENDER_BIN:-blender}"
for tool in "$godot" "$blender"; do
    command -v "$tool" >/dev/null || {
        echo "Missing $tool. Set GODOT_BIN and BLENDER_BIN or update PATH." >&2
        exit 127
    }
done
version=$("$godot" --version)
if [[ "$version" != 4.4.1.* ]]; then
    echo "Expected Godot 4.4.1, found $version" >&2
    exit 1
fi

"$blender" --background --factory-startup --disable-autoexec --python-exit-code 1 \
    --python scripts/blender/verify_f22a.py
"$godot" --headless --path . --editor --import
"$godot" --headless --path . --quit
"$godot" --headless --path . res://scenes/units/aircraft/f22a.tscn --quit
"$godot" --headless --path . --script res://scripts/blender/check_f22a.gd
git diff --check
