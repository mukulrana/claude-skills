#!/usr/bin/env bash
set -euo pipefail

ASSISTANT_DIR="$HOME/ClaudeStuff/assistant"
TODO_FILE="$ASSISTANT_DIR/todo.json"

[[ -f "$TODO_FILE" ]] || echo '{"next_id":1,"items":[]}' > "$TODO_FILE"

_read()  { cat "$TODO_FILE"; }
_write() {
  printf '%s\n' "$1" > "$TODO_FILE"
  _generate_md
}

_generate_archive_md() {
  local archive_json="$ASSISTANT_DIR/archive/todo.json"
  local md_file="$ASSISTANT_DIR/archive/todo.md"
  [[ -f "$archive_json" ]] || return
  {
    printf '# Archived Todos\n\n'
    cat "$archive_json" | jq -r '
      if (.items | length) == 0 then "No archived items."
      else
        .items[] |
        . as $item |
        (if .done then "- [x]" else "- [ ]" end) +
        " \(.id). \(.title)" +
        (if .due then " *(due: \(.due))*" else "" end) +
        (if .completed_on then " *(completed: \(.completed_on))*" else "" end),
        ((.subtasks // []) | to_entries[] |
          "  " + (if .value.done then "- [x]" else "- [ ]" end) +
          " \($item.id).\(.key + 1). \(.value.title)" +
          (if .value.due then " *(due: \(.value.due))*" else "" end) +
          (if .value.completed_on then " *(completed: \(.value.completed_on))*" else "" end)
        ),
        ""
      end
    '
  } > "$md_file"
}

_generate_md() {
  local md_file="$ASSISTANT_DIR/todo.md"
  {
    printf '# Todos\n\n'
    _read | jq -r '
      if (.items | length) == 0 then "No items yet."
      else
        .items[] |
        . as $item |
        (if .done then "- [x]" else "- [ ]" end) +
        " \(.id). \(.title)" +
        (if .due then " *(due: \(.due))*" else "" end) +
        (if .completed_on then " *(completed: \(.completed_on))*" else "" end),
        ((.subtasks // []) | to_entries[] |
          "  " + (if .value.done then "- [x]" else "- [ ]" end) +
          " \($item.id).\(.key + 1). \(.value.title)" +
          (if .value.due then " *(due: \(.value.due))*" else "" end) +
          (if .value.completed_on then " *(completed: \(.value.completed_on))*" else "" end)
        ),
        ""
      end
    '
  } > "$md_file"
}

cmd="${1:-list}"; shift || true

case "$cmd" in

# ── list ───────────────────────────────────────────────────────────────────
list)
  _read | jq -r '
    if (.items | length) == 0 then "No items yet." else
      .items[] |
      . as $item |
      (if .done then "[x]" else "[ ]" end) + " \(.id). \(.title)" +
      (if .due then " (due: \(.due))" else "" end),
      ((.subtasks // []) | to_entries[] |
        "    " + (if .value.done then "[x]" else "[ ]" end) +
        " \($item.id).\(.key + 1). \(.value.title)" +
        (if .value.due then " (due: \(.value.due))" else "" end))
    end
  '
  ;;

# ── today ──────────────────────────────────────────────────────────────────
today)
  TODAY=$(date +%Y-%m-%d)
  result=$(_read | jq -r --arg today "$TODAY" '
    .items[] as $item |
    (
      (if ($item.done == false and $item.due != null and $item.due <= $today) then
        [(if $item.due == $today then "(today)" else "(overdue: \($item.due))" end) + " \($item.id). \($item.title)"]
      else [] end)
      +
      [($item.subtasks // [] | to_entries[] |
        select(.value.done == false and .value.due != null and .value.due <= $today) |
        (if .value.due == $today then "(today)" else "(overdue: \(.value.due))" end) + " \($item.id).\(.key + 1). \(.value.title)")]
    )[]
  ')
  if [[ -z "$result" ]]; then
    echo "Nothing due today."
  else
    echo "$result"
  fi
  ;;

# ── add ────────────────────────────────────────────────────────────────────
add)
  title="${1:?'title required'}"; shift
  before=""; after=""; due=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --before) before="$2"; shift 2 ;;
      --after)  after="$2";  shift 2 ;;
      --due)    due="$2";    shift 2 ;;
      *) shift ;;
    esac
  done

  data=$(_read)
  nid=$(printf '%s' "$data" | jq '.next_id')

  if [[ -n "$due" ]]; then
    new_item=$(jq -n --argjson id "$nid" --arg t "$title" --arg d "$due" \
      '{id:$id,title:$t,done:false,due:$d,completed_on:null,subtasks:[]}')
  else
    new_item=$(jq -n --argjson id "$nid" --arg t "$title" \
      '{id:$id,title:$t,done:false,due:null,completed_on:null,subtasks:[]}')
  fi

  if [[ -n "$before" ]]; then
    new_data=$(printf '%s' "$data" | jq \
      --argjson item "$new_item" --argjson bid "$before" '
      .next_id += 1 |
      .items = [.items[] | if .id == $bid then ($item, .) else . end]
    ')
  elif [[ -n "$after" ]]; then
    new_data=$(printf '%s' "$data" | jq \
      --argjson item "$new_item" --argjson aid "$after" '
      .next_id += 1 |
      .items = [.items[] | if .id == $aid then (., $item) else . end]
    ')
  else
    new_data=$(printf '%s' "$data" | jq \
      --argjson item "$new_item" '.next_id += 1 | .items += [$item]')
  fi

  _write "$new_data"
  echo "Added [$nid] $title"
  ;;

# ── add-sub ────────────────────────────────────────────────────────────────
add-sub)
  pid="${1:?'parent id required'}"; shift
  title="${1:?'title required'}"; shift
  due=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --due) due="$2"; shift 2 ;;
      *) shift ;;
    esac
  done

  if [[ -n "$due" ]]; then
    sub=$(jq -n --arg t "$title" --arg d "$due" '{title:$t,done:false,due:$d,completed_on:null}')
  else
    sub=$(jq -n --arg t "$title" '{title:$t,done:false,due:null,completed_on:null}')
  fi
  new_data=$(_read | jq --argjson pid "$pid" --argjson sub "$sub" '
    .items = [.items[] | if .id == $pid then .subtasks += [$sub] else . end]
  ')
  _write "$new_data"
  sub_idx=$(_read | jq --argjson pid "$pid" '
    .items[] | select(.id == $pid) | .subtasks | length
  ')
  echo "Added [$pid.$sub_idx] $title"
  ;;

# ── done / undone ──────────────────────────────────────────────────────────
done|undone)
  flag=$([ "$cmd" = "done" ] && echo "true" || echo "false")
  if [[ "$cmd" = "done" ]]; then
    completed_on="\"$(date +%Y-%m-%d)\""
  else
    completed_on="null"
  fi
  id="${1:?'id required'}"
  if [[ "$id" == *.* ]]; then
    pid=$(printf '%s' "$id" | cut -d. -f1)
    sidx=$(( $(printf '%s' "$id" | cut -d. -f2) - 1 ))
    new_data=$(_read | jq --argjson pid "$pid" --argjson si "$sidx" --argjson f "$flag" --argjson c "$completed_on" '
      .items = [.items[] |
        if .id == $pid then .subtasks[$si].done = $f | .subtasks[$si].completed_on = $c else . end
      ]
    ')
  else
    new_data=$(_read | jq --argjson id "$id" --argjson f "$flag" --argjson c "$completed_on" '
      .items = [.items[] | if .id == $id then .done = $f | .completed_on = $c else . end]
    ')
  fi
  _write "$new_data"
  echo "Marked [$id] as $cmd"
  ;;

# ── remove ─────────────────────────────────────────────────────────────────
remove)
  id="${1:?'id required'}"
  if [[ "$id" == *.* ]]; then
    pid=$(printf '%s' "$id" | cut -d. -f1)
    sidx=$(( $(printf '%s' "$id" | cut -d. -f2) - 1 ))
    new_data=$(_read | jq --argjson pid "$pid" --argjson si "$sidx" '
      .items = [.items[] |
        if .id == $pid then .subtasks = (.subtasks | del(.[$si])) else . end
      ]
    ')
  else
    new_data=$(_read | jq --argjson id "$id" '
      .items = [.items[] | select(.id != $id)]
    ')
  fi
  _write "$new_data"
  echo "Removed [$id]"
  ;;

# ── due ────────────────────────────────────────────────────────────────────
due)
  id="${1:?'id required'}"; date_val="${2:?'date required (YYYY-MM-DD)'}"
  if [[ "$id" == *.* ]]; then
    pid=$(printf '%s' "$id" | cut -d. -f1)
    sidx=$(( $(printf '%s' "$id" | cut -d. -f2) - 1 ))
    new_data=$(_read | jq --argjson pid "$pid" --argjson si "$sidx" --arg d "$date_val" '
      .items = [.items[] |
        if .id == $pid then .subtasks[$si].due = $d else . end
      ]
    ')
  else
    new_data=$(_read | jq --argjson id "$id" --arg d "$date_val" '
      .items = [.items[] | if .id == $id then .due = $d else . end]
    ')
  fi
  _write "$new_data"
  echo "Due date set for [$id]: $date_val"
  ;;

# ── completed ──────────────────────────────────────────────────────────────
completed)
  on=""; since=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --on)    on="$2";    shift 2 ;;
      --since) since="$2"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$on" || -n "$since" ]] || { echo "Provide --on YYYY-MM-DD or --since YYYY-MM-DD"; exit 1; }

  ARCHIVE_FILE="$ASSISTANT_DIR/archive/todo.json"
  [[ -f "$ARCHIVE_FILE" ]] || echo '{"items":[]}' > "$ARCHIVE_FILE"

  if [[ -n "$on" ]]; then
    filter='.completed_on == $d'
    date_val="$on"
  else
    filter='.completed_on != null and .completed_on >= $d'
    date_val="$since"
  fi

  result=$( { _read; cat "$ARCHIVE_FILE"; } | jq -r --arg d "$date_val" '
    .items[] as $item |
    (
      ([$item | select('"$filter"')] | map("\(.id). \(.title) (completed: \(.completed_on))")) +
      [($item.subtasks // [] | to_entries[] |
        select(.value | '"$filter"') |
        "\($item.id).\(.key + 1). \(.value.title) (completed: \(.value.completed_on))")]
    )[]
  ')

  if [[ -z "$result" ]]; then
    echo "Nothing completed for that range."
  else
    echo "$result"
  fi
  ;;

# ── rename ─────────────────────────────────────────────────────────────────
rename)
  id="${1:?'id required'}"; title="${2:?'new title required'}"
  new_data=$(_read | jq --argjson id "$id" --arg t "$title" '
    .items = [.items[] | if .id == $id then .title = $t else . end]
  ')
  _write "$new_data"
  echo "Renamed [$id] to: $title"
  ;;

# ── clear-done ─────────────────────────────────────────────────────────────
clear-done)
  new_data=$(_read | jq '
    .items = [.items[] | select(.done == false) |
      .subtasks = [.subtasks[] | select(.done == false)]
    ]
  ')
  _write "$new_data"
  echo "Cleared all completed items."
  ;;

# ── archive ────────────────────────────────────────────────────────────────
archive)
  ARCHIVE_FILE="$ASSISTANT_DIR/archive/todo.json"
  [[ -f "$ARCHIVE_FILE" ]] || echo '{"items":[]}' > "$ARCHIVE_FILE"

  if [[ $# -gt 0 ]]; then
    # Surgical: archive a single item by id
    id="$1"
    item=$(_read | jq --argjson id "$id" '[.items[] | select(.id == $id)]')
    count=$(printf '%s' "$item" | jq 'length')
    if [[ "$count" -eq 0 ]]; then
      echo "Item [$id] not found."
      exit 1
    fi
    archive_data=$(cat "$ARCHIVE_FILE")
    new_archive=$(printf '%s' "$archive_data" | jq --argjson items "$item" '.items += $items')
    printf '%s\n' "$new_archive" > "$ARCHIVE_FILE"
    new_data=$(_read | jq --argjson id "$id" '.items = [.items[] | select(.id != $id)]')
    _write "$new_data"
    _generate_archive_md
    echo "Archived [$id]."
  else
    # Sweep: archive all done items
    done_items=$(_read | jq '[.items[] | select(.done == true)]')
    count=$(printf '%s' "$done_items" | jq 'length')
    if [[ "$count" -eq 0 ]]; then
      echo "No completed items to archive."
      exit 0
    fi
    archive_data=$(cat "$ARCHIVE_FILE")
    new_archive=$(printf '%s' "$archive_data" | jq --argjson items "$done_items" '.items += $items')
    printf '%s\n' "$new_archive" > "$ARCHIVE_FILE"
    new_data=$(_read | jq '
      .items = [.items[] | select(.done == false)]
    ')
    _write "$new_data"
    _generate_archive_md
    echo "Archived $count completed item(s)."
  fi
  ;;

-h|--help|help)
  cat <<'EOF'
Usage: todo.sh <command> [args]

Commands:
  list                        Show all items
  today                       Show due/overdue items
  add "title" [--due YYYY-MM-DD] [--before <id> | --after <id>]
                              Add a new item
  add-sub <parent_id> "title" [--due YYYY-MM-DD]
                              Add a subtask under an item
  done <id>                   Mark item/subtask done (id or id.subidx), stamps completed_on
  undone <id>                 Mark item/subtask not done, clears completed_on
  completed --on YYYY-MM-DD | --since YYYY-MM-DD
                              List items/subtasks completed on/since a date (checks archive too)
  rename <id> "new title"     Rename an item
  due <id> YYYY-MM-DD         Set an item's or subtask's due date (id or id.subidx)
  remove <id>                 Remove an item/subtask (id or id.subidx)
  clear-done                  Delete (not archive) all completed items/subtasks
  archive <id>                Move a single item to archive/todo.json (surgical, subtasks untouched)
  archive                     Sweep: archive ALL done items, AND strip (delete, not archive)
                              completed subtasks under still-active parents
  -h, --help                  Show this help
EOF
  ;;

*)
  echo "Unknown command: $cmd"
  echo "Commands: list, today, add, add-sub, done, undone, remove, due, rename, clear-done, archive [id]"
  echo "Run 'todo.sh --help' for details."
  exit 1
  ;;
esac
