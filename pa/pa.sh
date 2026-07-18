#!/usr/bin/env bash
set -euo pipefail

ASSISTANT_DIR="$HOME/ClaudeStuff/assistant"
NOTES_DIR="$ASSISTANT_DIR/notes"
ARCHIVE_DIR="$ASSISTANT_DIR/archive/notes"
NOTES_INDEX="$NOTES_DIR/_index.md"
ARCHIVE_INDEX="$ARCHIVE_DIR/_index.md"

cmd="${1:-help}"; shift || true

case "$cmd" in

# ── archive-project ────────────────────────────────────────────────────────
archive-project)
  slug="${1:?'slug required (e.g. run-10440-trace-propagation)'}"
  src="$NOTES_DIR/$slug.md"
  dst="$ARCHIVE_DIR/$slug.md"

  [[ -f "$src" ]] || { echo "No note found: $src"; exit 1; }

  # Move file to archive
  mv "$src" "$dst"

  # Remove from active index
  grep -v "$slug" "$NOTES_INDEX" > "$NOTES_INDEX.tmp" && mv "$NOTES_INDEX.tmp" "$NOTES_INDEX"

  # Add to archive index (extract title from first line of file)
  title=$(head -1 "$dst" | sed 's/^# //')
  echo "- [$title]($slug.md)" >> "$ARCHIVE_INDEX"

  echo "Archived: $slug"
  echo ""
  echo "--- FILE CONTENTS FOR REVIEW ---"
  cat "$dst"
  ;;

# ── list-archive ───────────────────────────────────────────────────────────
list-archive)
  echo "=== Archived Notes ==="
  cat "$ARCHIVE_INDEX"
  ;;

*)
  echo "Commands: archive-project <slug>, list-archive"
  exit 1
  ;;
esac
