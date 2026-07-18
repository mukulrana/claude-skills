# PA — Personal Work Assistant for Claude Code

A `/pa` skill for Claude Code that gives you a persistent personal assistant across sessions. Manages your todos, project notes, and memory — all stored as plain files on disk.

## What it does

- **Todos** — add, prioritize, complete, archive. Two levels deep (items + sub-items). Due dates supported.
- **Notes** — tell Claude something about a project and it finds the right file, finds the right section, and places it contextually. You just talk; it organizes.
- **Memory** — working memory (who's doing what right now) and long-term memory (stable facts, key decisions that outlive projects).
- **Archive** — manually archive completed todos and closed projects. When archiving a project, Claude walks you through promoting important decisions to long-term memory before closing it out.

## Prerequisites

- [Claude Code](https://claude.ai/code) installed
- `jq` installed (`brew install jq` on macOS)

## Setup

Tell Claude Code:

> "Set up the PA skill for me. The README is at `~/ClaudeStuff/assistant/README.md` — follow the setup instructions there."

Or do it manually:

**1. Create the data directory:**
```bash
mkdir -p ~/ClaudeStuff/assistant/notes
mkdir -p ~/ClaudeStuff/assistant/archive/notes
```

**2. Initialize data files:**
```bash
echo '{"next_id":1,"items":[]}' > ~/ClaudeStuff/assistant/todo.json
echo '# Memory\n' > ~/ClaudeStuff/assistant/memory.md
echo '# Long-term Memory\n' > ~/ClaudeStuff/assistant/long-term.md
echo '# Notes Index\n' > ~/ClaudeStuff/assistant/notes/_index.md
echo '# Archive - Notes Index\n' > ~/ClaudeStuff/assistant/archive/notes/_index.md
```

**3. Copy the scripts** (`todo.sh` and `pa.sh`) to `~/ClaudeStuff/assistant/` and make them executable:
```bash
chmod +x ~/ClaudeStuff/assistant/todo.sh
chmod +x ~/ClaudeStuff/assistant/pa.sh
```

**4. Install the skill:**
```bash
mkdir -p ~/.claude/skills/pa
# copy skill.md to ~/.claude/skills/pa/skill.md
```

## File structure

```
~/ClaudeStuff/assistant/
  todo.json          ← active todos
  memory.md          ← current working context (who's doing what)
  long-term.md       ← stable facts + decisions that outlive projects
  todo.sh            ← todo operations script
  pa.sh              ← archive operations script
  notes/
    _index.md        ← index of active project notes
    <topic>.md       ← one file per project/topic
  archive/
    todo.json        ← completed todos
    notes/
      _index.md      ← index of archived notes
      <topic>.md     ← closed project files
```

## Usage

Invoke with `/pa` in Claude Code, then just talk naturally:

```
/pa what's due today?
/pa add a todo: send the design doc to Akhil
/pa this is more important than item 3
/pa note that Logan said the SDK connector list is ready
/pa remember that Priya is the UX lead
/pa archive completed todos
/pa archive project run-10440-trace-propagation
/pa what did we decide on RUN-9946? (checks archive if needed)
```

## Todo script reference

```bash
./todo.sh list
./todo.sh today
./todo.sh add "title" [--before <id>] [--after <id>] [--due YYYY-MM-DD]
./todo.sh add-sub <parent_id> "title"
./todo.sh done <id>          # use 1.2 format for sub-items
./todo.sh undone <id>
./todo.sh rename <id> "new title"
./todo.sh remove <id>
./todo.sh due <id> YYYY-MM-DD
./todo.sh archive            # sweep done items to archive/todo.json
./todo.sh clear-done         # delete done items permanently
```

## Archive script reference

```bash
./pa.sh archive-project <slug>    # e.g. run-10440-trace-propagation
./pa.sh list-archive
```

When you archive a project, Claude reads through the note and asks what decisions should be promoted to `long-term.md` before closing it out.

## Customising the data location

Everything defaults to `~/ClaudeStuff/assistant/`. To change it, update the `ASSISTANT_DIR` variable at the top of both `todo.sh` and `pa.sh`, and update the paths in `~/.claude/skills/pa/skill.md`.
