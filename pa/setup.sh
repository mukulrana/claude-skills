#!/usr/bin/env bash
set -euo pipefail

ASSISTANT_DIR="$HOME/ClaudeStuff/assistant"
SKILL_DIR="$HOME/.claude/skills/pa"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "$ASSISTANT_DIR/notes" "$ASSISTANT_DIR/archive/notes"

[[ -f "$ASSISTANT_DIR/todo.json" ]] || echo '{"next_id":1,"items":[]}' > "$ASSISTANT_DIR/todo.json"
[[ -f "$ASSISTANT_DIR/archive/todo.json" ]] || echo '{"items":[]}' > "$ASSISTANT_DIR/archive/todo.json"
[[ -f "$ASSISTANT_DIR/memory.md" ]] || printf '# Memory\n' > "$ASSISTANT_DIR/memory.md"
[[ -f "$ASSISTANT_DIR/long-term.md" ]] || printf '# Long-term Memory\n' > "$ASSISTANT_DIR/long-term.md"
[[ -f "$ASSISTANT_DIR/notes/_index.md" ]] || printf '# Notes Index\n' > "$ASSISTANT_DIR/notes/_index.md"
[[ -f "$ASSISTANT_DIR/archive/notes/_index.md" ]] || printf '# Archive - Notes Index\n' > "$ASSISTANT_DIR/archive/notes/_index.md"

cp "$SCRIPT_DIR/todo.sh" "$ASSISTANT_DIR/todo.sh"
cp "$SCRIPT_DIR/pa.sh" "$ASSISTANT_DIR/pa.sh"
chmod +x "$ASSISTANT_DIR/todo.sh" "$ASSISTANT_DIR/pa.sh"

mkdir -p "$SKILL_DIR"
cp "$SCRIPT_DIR/skill.md" "$SKILL_DIR/skill.md"

echo "PA is set up:"
echo "  data + scripts -> $ASSISTANT_DIR"
echo "  skill          -> $SKILL_DIR/skill.md"
echo "Run /pa in Claude Code to get started."
