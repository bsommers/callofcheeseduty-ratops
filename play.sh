#!/bin/sh
# Portable launcher for KÄSEKRIEG: RAT OPS (handles cold-clone .godot/ import automatically).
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
ROOT="$(cd -P "$(dirname "$SELF")" && pwd)"
GAME_DIR="$ROOT/game"

usage() {
  cat <<'EOF'
Usage: ./play.sh [options] [-- <godot-args>...]

Launch KÄSEKRIEG: RAT OPS from a source checkout, bootstrapping game/.godot/ on first run.

Options:
  --level <id>     Skip the title screen and start a level (e1m1..e1m6)
  --editor         Open the project in the Godot editor
  --reimport       Force re-running Godot's headless --import before launching
  --import-only    Ensure game/.godot/ is imported and exit without launching
  --godot <path>   Explicit path or command name for the Godot 4.7 binary
  --dry-run        Print resolved Godot binary, cache status, and commands; do not run
  -v, --verbose    Print resolved paths and import output to stderr
  -h, --help       Show this help and exit

Environment:
  GODOT            Path or command name for Godot (overridden by --godot).
                   Auto-search order: --godot > $GODOT > .tools/godot/ > PATH (godot, godot4) > macOS Godot.app

Examples:
  ./play.sh
  ./play.sh --level e1m1
  ./play.sh --editor
  GODOT=/path/to/godot ./play.sh -- --windowed
EOF
}

LEVEL=""
MODE="play"
REIMPORT=0
IMPORT_ONLY=0
GODOT_ARG=""
DRY_RUN=0
VERBOSE=0

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help)
      usage
      exit 0
      ;;
    --level)
      if [ $# -lt 2 ]; then
        printf '%s\n' "play.sh: --level requires a value (e1m1..e1m6)" >&2
        exit 2
      fi
      LEVEL="$2"
      shift 2
      ;;
    --level=*)
      LEVEL="${1#--level=}"
      shift
      ;;
    --editor)
      MODE="editor"
      shift
      ;;
    --reimport)
      REIMPORT=1
      shift
      ;;
    --import-only)
      IMPORT_ONLY=1
      shift
      ;;
    --godot)
      if [ $# -lt 2 ]; then
        printf '%s\n' "play.sh: --godot requires a path or command name" >&2
        exit 2
      fi
      GODOT_ARG="$2"
      shift 2
      ;;
    --godot=*)
      GODOT_ARG="${1#--godot=}"
      shift
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    -v|--verbose)
      VERBOSE=1
      shift
      ;;
    --)
      shift
      break
      ;;
    -*)
      printf '%s\n' "play.sh: unknown option '$1' (run with --help for usage)" >&2
      exit 2
      ;;
    *)
      printf '%s\n' "play.sh: unexpected argument '$1' (pass Godot args after '--'; run with --help for usage)" >&2
      exit 2
      ;;
  esac
done

if [ ! -f "$GAME_DIR/project.godot" ]; then
  printf '%s\n' "play.sh: missing project file at $GAME_DIR/project.godot" >&2
  exit 1
fi

if [ "$MODE" = "editor" ] && [ -n "$LEVEL" ]; then
  printf '%s\n' "play.sh: --editor cannot be combined with --level" >&2
  exit 2
fi

if [ "$MODE" = "editor" ] && [ "$IMPORT_ONLY" -eq 1 ]; then
  printf '%s\n' "play.sh: --editor cannot be combined with --import-only" >&2
  exit 2
fi

if [ -n "$LEVEL" ]; then
  case "$LEVEL" in
    e1m1|e1m2|e1m3|e1m4|e1m5|e1m6) ;;
    *)
      printf '%s\n' "play.sh: unknown level '$LEVEL' (expected one of: e1m1, e1m2, e1m3, e1m4, e1m5, e1m6)" >&2
      exit 1
      ;;
  esac
fi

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
  if [ -n "$GODOT_ARG" ]; then
    if resolve_explicit_godot "$GODOT_ARG"; then
      return 0
    fi
    printf '%s\n' "play.sh: --godot='$GODOT_ARG' is not an executable file or command" >&2
    return 1
  fi

  if [ -n "${GODOT:-}" ]; then
    if resolve_explicit_godot "$GODOT"; then
      return 0
    fi
    printf '%s\n' "play.sh: GODOT='$GODOT' is not an executable file or command" >&2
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

  printf '%s\n' "play.sh: Godot 4.7.x not found; install from https://godotengine.org, put 'godot' on PATH, or pass --godot /path/to/godot" >&2
  return 1
}

needs_import() {
  [ "$REIMPORT" -eq 1 ] && return 0
  [ -f "$GAME_DIR/.godot/global_script_class_cache.cfg" ] || return 0
  [ -d "$GAME_DIR/.godot/imported" ] || return 0
  set -- "$GAME_DIR/.godot/imported"/*
  [ -e "$1" ] || return 0
  return 1
}

format_cmd() {
  first=1
  for a in "$@"; do
    if [ "$first" -eq 1 ]; then
      first=0
    else
      printf ' '
    fi
    case "$a" in
      *[!A-Za-z0-9_.,:/=@+-]*|'')
        esc="$(printf '%s' "$a" | sed "s/'/'\\\\''/g")"
        printf "'%s'" "$esc"
        ;;
      *)
        printf '%s' "$a"
        ;;
    esac
  done
  printf '\n'
}

GODOT_BIN="$(resolve_godot)"
GODOT_VER="$("$GODOT_BIN" --version 2>/dev/null | head -n 1 || true)"

case "$GODOT_VER" in
  1.*|2.*|3.*)
    printf '%s\n' "play.sh: found Godot $GODOT_VER at $GODOT_BIN, but Godot 4.7.x is required" >&2
    exit 1
    ;;
  4.0.*|4.1.*|4.2.*|4.3.*|4.4.*|4.5.*|4.6.*)
    printf '%s\n' "play.sh: warning: found Godot $GODOT_VER; this project targets Godot 4.7.x" >&2
    ;;
esac

if [ "$VERBOSE" -eq 1 ]; then
  printf '%s\n' "play.sh: godot: $GODOT_BIN (${GODOT_VER:-unknown})" >&2
fi
if [ "$DRY_RUN" -eq 1 ]; then
  printf '%s\n' "godot: $GODOT_BIN (${GODOT_VER:-unknown})"
fi

if { [ "$MODE" != "editor" ] || [ "$REIMPORT" -eq 1 ]; } && needs_import; then
  if [ "$DRY_RUN" -eq 1 ]; then
    printf 'import: '
    format_cmd "$GODOT_BIN" --headless --path "$GAME_DIR" --import
  else
    printf '%s\n' "play.sh: importing assets and script class cache (first run, ~10-30s)..." >&2
    if [ "$VERBOSE" -eq 1 ]; then
      if ! "$GODOT_BIN" --headless --path "$GAME_DIR" --import >&2; then
        printf '%s\n' "play.sh: asset import failed" >&2
        exit 1
      fi
    else
      LOG="$(mktemp)"
      trap 'rm -f "$LOG"' EXIT INT TERM
      if ! "$GODOT_BIN" --headless --path "$GAME_DIR" --import >"$LOG" 2>&1; then
        tail -n 40 "$LOG" >&2 || true
        printf '%s\n' "play.sh: asset import failed (see output above)" >&2
        exit 1
      fi
      if [ ! -f "$GAME_DIR/.godot/global_script_class_cache.cfg" ]; then
        tail -n 40 "$LOG" >&2 || true
        printf '%s\n' "play.sh: asset import completed without creating global_script_class_cache.cfg" >&2
        exit 1
      fi
      rm -f "$LOG"
      trap - EXIT INT TERM
    fi
    if [ ! -f "$GAME_DIR/.godot/global_script_class_cache.cfg" ]; then
      printf '%s\n' "play.sh: asset import completed without creating global_script_class_cache.cfg" >&2
      exit 1
    fi
  fi
elif [ "$VERBOSE" -eq 1 ]; then
  printf '%s\n' "play.sh: import cache present ($GAME_DIR/.godot)" >&2
fi

if [ "$IMPORT_ONLY" -eq 1 ]; then
  if [ "$DRY_RUN" -eq 1 ]; then
    printf '%s\n' "import-only: done"
  elif [ "$VERBOSE" -eq 1 ]; then
    printf '%s\n' "play.sh: import cache ready ($GAME_DIR/.godot)" >&2
  fi
  exit 0
fi

if [ "$MODE" = "editor" ]; then
  set -- --editor --path "$GAME_DIR" "$@"
elif [ -z "$LEVEL" ]; then
  set -- --path "$GAME_DIR" "$@"
else
  HAS_SEP=0
  for _arg in "$@"; do
    if [ "$_arg" = "--" ]; then
      HAS_SEP=1
      break
    fi
  done
  if [ "$HAS_SEP" -eq 1 ]; then
    set -- --path "$GAME_DIR" "$@" "--level=$LEVEL"
  else
    set -- --path "$GAME_DIR" "$@" -- "--level=$LEVEL"
  fi
fi

if [ "$DRY_RUN" -eq 1 ]; then
  printf 'launch: '
  format_cmd "$GODOT_BIN" "$@"
  exit 0
fi

if [ "$VERBOSE" -eq 1 ]; then
  printf 'play.sh: exec: ' >&2
  format_cmd "$GODOT_BIN" "$@" >&2
fi

exec "$GODOT_BIN" "$@"
