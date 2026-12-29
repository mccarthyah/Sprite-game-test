#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ -z "${GODOT_EXE:-}" ]]; then
	if [[ -x "$ROOT/.tools/godot/Godot_v4.7.2-stable_linux.x86_64" ]]; then
		GODOT_EXE="$ROOT/.tools/godot/Godot_v4.7.2-stable_linux.x86_64"
	else
		GODOT_EXE="godot"
	fi
fi
if [[ "$GODOT_EXE" == */* && ! -x "$GODOT_EXE" ]]; then
	echo "Godot executable not found: $GODOT_EXE" >&2
	exit 1
fi
if ! command -v "$GODOT_EXE" >/dev/null 2>&1 && [[ "$GODOT_EXE" != */* ]]; then
	echo "Set GODOT_EXE to the Godot 4.7.2 executable." >&2
	exit 1
fi
VERSION="$("$GODOT_EXE" --version)"
if [[ "$VERSION" != 4.7.2.* ]]; then
	echo "Riftwatch Web exports require Godot 4.7.2; found: $VERSION" >&2
	exit 1
fi

rm -rf "$ROOT/build/web"
mkdir -p "$ROOT/build/web"
"$GODOT_EXE" --headless --path "$ROOT" --export-release Web "$ROOT/build/web/index.html"
touch "$ROOT/build/web/.nojekyll"
echo "Web export ready in $ROOT/build/web (serve over HTTP(S))."
