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
# Godot emits one extra blank line at EOF; keep generated text patches clean.
sed -i.bak -e '${/^$/d}' "$ROOT/build/web/index.html"
rm -f "$ROOT/build/web/index.html.bak"
touch "$ROOT/build/web/.nojekyll"
# Keep the checked-in Pages artifact in sync with the local export.
rm -rf "$ROOT/docs"
mkdir -p "$ROOT/docs"
cp -a "$ROOT/build/web/." "$ROOT/docs/"
echo "Web export ready in $ROOT/build/web and $ROOT/docs (serve over HTTP(S))."
