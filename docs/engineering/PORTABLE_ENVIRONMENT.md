# Portable Development Environment

This repository must not depend on the absolute directory where it is cloned.

## Repository root

Tools should determine the project root from their own location or accept:

`-GamePath`

Never embed a developer's home directory, OneDrive directory, drive letter, or clone location into gameplay code or committed tooling.

## Godot

Portable helpers resolve Godot in this order:

1. `-GodotPath`
2. `GODOT_PATH` environment variable
3. `godot.exe`, `godot4.exe`, or `godot` on PATH
4. Running Godot process
5. Common Windows installation paths

A development computer may therefore clone the repository anywhere.

Example:

`D:\Development\chatgpt-game`

and configure:

`GODOT_PATH=D:\Tools\Godot_v4.4.1-stable_win64.exe`

## Codex rule

Codex must use repository-relative paths and `res://` resource paths.

Codex must never assume the repository is stored under the original development computer's OneDrive directory.