#!/bin/bash
set -uo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
TARGET_HOME="${DOTFILES_TARGET_HOME:-$HOME}"
status=0

fail() { printf 'FAIL %s\n' "$*" >&2; status=1; }
if [ "$(uname -s)" != Darwin ]; then
  printf '%s\n' 'Agent setup requires macOS. Use install.ps1 on Windows. The legacy installer still supports Linux.' >&2
  exit 2
fi
for required in "$HERE/packages.tsv" "$HERE/skills.tsv" "$ROOT/.config/agents/AGENTS.md"; do
  [ -r "$required" ] || { printf 'FAIL Missing setup source: %s\n' "$required" >&2; exit 1; }
done

export PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"
export GIT_OPTIONAL_LOCKS=0

while IFS=$'\t' read -r tool kind package win_kind win_package; do
  case "$tool" in ''|'#'*) continue ;; esac
  if command -v "$tool" >/dev/null 2>&1 && "$tool" --version >/dev/null 2>&1; then
    printf 'OK tool %s\n' "$tool"
  elif ! command -v brew >/dev/null 2>&1; then
    fail "Install Homebrew before installing $tool."
  elif brew install "--$kind" "$package" && "$tool" --version >/dev/null 2>&1; then
    printf 'OK installed %s\n' "$tool"
  else
    fail "Installation failed: $tool"
  fi
done < "$HERE/packages.tsv"

sync_path() {
  local source="$1" target="$2" parent stage backup backup_dir
  if [ ! -e "$source" ]; then
    fail "Missing source: $source"; return
  fi
  if [ -d "$source" ] && [ -d "$target" ] && diff -qr "$source" "$target" >/dev/null 2>&1; then
    printf 'OK config %s\n' "$target"; return
  elif [ -f "$source" ] && [ -f "$target" ] && cmp -s "$source" "$target"; then
    printf 'OK config %s\n' "$target"; return
  fi
  parent="$(dirname "$target")"
  mkdir -p "$parent" || { fail "Cannot create $parent"; return; }
  stage="$(mktemp -d "$parent/.dotfiles.XXXXXX")" || { fail "Cannot stage $target"; return; }
  if ! cp -R "$source" "$stage/content"; then
    rm -rf "$stage"; fail "Cannot copy $source"; return
  fi
  backup=""
  if [ -e "$target" ] || [ -L "$target" ]; then
    mkdir -p "$backup_root" || { rm -rf "$stage"; fail "Cannot create backup directory"; return; }
    backup_dir="$(mktemp -d "$backup_root/backup.XXXXXX")" || { rm -rf "$stage"; fail "Cannot create backup directory"; return; }
    backup="$backup_dir/$(basename "$target")"
    if [ -e "$backup" ] || [ -L "$backup" ] || ! mv "$target" "$backup"; then
      rm -rf "$stage"; fail "Cannot back up $target"; return
    fi
    printf 'BACKUP %s\n' "$backup"
  fi
  if mv "$stage/content" "$target"; then
    printf 'OK copied %s\n' "$target"
  else
    [ -z "$backup" ] || mv "$backup" "$target"
    fail "Cannot install $target"
  fi
  rm -rf "$stage"
}

backup_root="$TARGET_HOME/.local/share/dotfiles/backups"
CODEX_DIR="${CODEX_HOME:-$TARGET_HOME/.codex}"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$TARGET_HOME/.claude}"
sync_path "$ROOT/.config/agents/AGENTS.md" "$CODEX_DIR/AGENTS.md"
sync_path "$ROOT/.config/agents/AGENTS.md" "$CLAUDE_DIR/CLAUDE.md"

cache_root="$TARGET_HOME/.local/share/dotfiles/sources"
ensure_source() {
  local repo="$1" pin="$2" cache="$cache_root/$2" stage head dirty
  if [ -d "$cache" ]; then
    if ! head="$(git -C "$cache" rev-parse HEAD 2>/dev/null)" ||
       ! dirty="$(git -C "$cache" status --porcelain --untracked-files=all 2>/dev/null)" ||
       [ "$head" != "$pin" ] || [ -n "$dirty" ]; then
      fail "Changed skill snapshot: $cache"; return 1
    fi
    return 0
  fi
  mkdir -p "$cache_root" || { fail "Cannot create skill cache."; return 1; }
  stage="$(mktemp -d "$cache_root/.fetch.XXXXXX")" || { fail "Cannot stage skill snapshot."; return 1; }
  if git init --quiet "$stage" &&
     git -C "$stage" remote add origin "$repo" &&
     git -C "$stage" -c core.autocrlf=false fetch --quiet --depth 1 origin "$pin" &&
     git -C "$stage" -c core.autocrlf=false checkout --quiet --detach FETCH_HEAD &&
     [ "$(git -C "$stage" rev-parse HEAD)" = "$pin" ] && mv "$stage" "$cache"; then
    return 0
  fi
  rm -rf "$stage"
  fail "Cannot fetch skill snapshot: $pin"; return 1
}

last_pin=""
source_ok=0
while IFS=$'\t' read -r repo pin path name; do
  case "$repo" in ''|'#'*) continue ;; esac
  if [ "$pin" != "$last_pin" ]; then
    source_ok=0
    ensure_source "$repo" "$pin" && source_ok=1
    last_pin="$pin"
  fi
  [ "$source_ok" -eq 1 ] || continue
  source="$cache_root/$pin/$path"
  if [ ! -f "$source/SKILL.md" ]; then
    fail "Missing skill entry point: $path"; continue
  fi
  sync_path "$source" "$TARGET_HOME/.agents/skills/$name"
  sync_path "$source" "$CLAUDE_DIR/skills/$name"
done < "$HERE/skills.tsv"

exit "$status"
