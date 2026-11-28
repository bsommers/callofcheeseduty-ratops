#!/bin/sh
# Run Godot for this project. Resolution order:
#   GODOT env var > .tools/godot/Godot_v4.7.2-stable_linux.x86_64 > .tools/godot/Godot* > PATH (godot, godot4) > macOS Godot.app
set -eu

SELF="$0"
while [ -L "$SELF" ]; do
  DIR="$(cd -P "$(dirname "$SELF")" && pwd)"
  TARGET="$(readlink "$SELF")"
  case "$TARGET" in
    /*) SELF="$TARGET" ;;
    *) SELF="$DIR/$TARGET" ;;
  esac
done
SCRIPT_DIR="$(cd -P "$(dirname "$SELF")" && pwd)"
ROOT="$(cd -P "$SCRIPT_DIR/.." && pwd)"

resolve_explicit_godot() {
  cand="$1"
  if [ -x "$cand" ] && [ ! -d "$cand" ]; then
    printf '%s\n' "$cand"
    return 0
  fi
  found="$(command -v "$cand" 2>/dev/null || true)"
  if [ -n "$found" ] && [ -x "$found" ] && [ ! -d "$found" ]; then
    printf '%s\n' "$found"
    return 0
  fi
  return 1
}

resolve_godot() {
  if [ -n "${GODOT:-}" ]; then
    if resolve_explicit_godot "$GODOT"; then
      return 0
    fi
    printf '%s\n' "tools/godot.sh: GODOT='$GODOT' is not an executable file or command" >&2
    return 1
  fi

  pinned="$ROOT/.tools/godot/Godot_v4.7.2-stable_linux.x86_64"
  if [ -x "$pinned" ] && [ ! -d "$pinned" ]; then
    printf '%s\n' "$pinned"
    return 0
  fi

  for cand in "$ROOT/.tools/godot"/Godot*; do
    if [ -x "$cand" ] && [ ! -d "$cand" ]; then
      printf '%s\n' "$cand"
      return 0
    fi
  done

  for cmd in godot godot4; do
    found="$(command -v "$cmd" 2>/dev/null || true)"
    if [ -n "$found" ] && [ -x "$found" ] && [ ! -d "$found" ]; then
      printf '%s\n' "$found"
      return 0
    fi
  done

  for app in "/Applications/Godot.app/Contents/MacOS/Godot" "${HOME:-}/Applications/Godot.app/Contents/MacOS/Godot"; do
    if [ -x "$app" ] && [ ! -d "$app" ]; then
      printf '%s\n' "$app"
      return 0
    fi
  done

  printf '%s\n' "tools/godot.sh: Godot 4.7.x not found; install from https://godotengine.org, put 'godot' on PATH, or set GODOT=/path/to/godot" >&2
  return 1
}

GODOT_BIN="$(resolve_godot)"
exec "$GODOT_BIN" "$@"
