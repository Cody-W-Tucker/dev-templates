usage() {
  cat <<'EOF'
Usage: playbook-agents show
       playbook-agents init
       playbook-agents adopt
       playbook-agents rules
       playbook-agents layers [--global FILE]... [PATH]

show   Print the shared instructions of the playbook version this project runs:
       checks, decisions, the delivery route and reporting. Inside a No Mistakes
       pipeline step it leaves out "## Making changes", which is for the agent
       delivering the change.
init   Point a new project's AGENTS.md at show. Does nothing once "## Playbook"
       is there, or while the file still has its own "## Making changes".
adopt  Point an existing AGENTS.md at show, whatever else it says, and name the
       sections that may be old copies of the shared instructions.
rules  Print the rules for writing AGENTS.md and other agent instruction files.
layers Print every instruction layer an agent reads when working on PATH (default:
       the project root), lowest precedence first: each --global file, the shared
       instructions, the root AGENTS.md or CLAUDE.md, then each folder AGENTS.md
       down to PATH. Ends with the playbook's lessons, its settled positions, so a
       reviewer can find a layer that contradicts another layer or a lesson.
EOF
}

agents_root() {
  git rev-parse --show-toplevel 2>/dev/null || pwd -P
}

agents_text() {
  local alias=""
  if [ -f "$1/flake.lock" ]; then
    alias=$(jq -r '.nodes as $n | $n.root.inputs | to_entries[] | select(.key != "playbook" and (.value | type) == "string" and $n[.value].original.repo == "dev-templates") | .key' "$1/flake.lock" 2>/dev/null | head -n 1 || true)
  fi
  if [ -f "$1/flake.lock" ] && jq -e '.nodes.root.inputs.playbook' "$1/flake.lock" >/dev/null 2>&1; then
    cat "$2"
  elif [ -n "$alias" ]; then
    sed "s|nix run --inputs-from \. playbook#|nix run --inputs-from . ${alias}#|g" "$2"
  else
    sed "s|nix run --inputs-from \. playbook#|nix run $PLAYBOOK_URL#|g" "$2"
  fi
}

agents_show() {
  if [ -n "${NO_MISTAKES_GATE:-}" ]; then
    agents_text "$1" "$PLAYBOOK_AGENTS" | sed '/^## Making changes$/,/^## /{/^## Making changes$/d;/^## /!d}'
  else
    agents_text "$1" "$PLAYBOOK_AGENTS"
  fi
}

agents_point() {
  local root=$1 file=$1/AGENTS.md
  if [ -s "$file" ]; then
    [ -z "$(tail -c 1 "$file")" ] || printf '\n' >>"$file"
    printf '\n' >>"$file"
  fi
  agents_text "$root" "$PLAYBOOK_AGENTS_POINTER" >>"$file"
  printf 'Pointed %s at the playbook instructions.\n' "$file"
}

agents_has() {
  [ -f "$1/AGENTS.md" ] && grep -qixF "$2" "$1/AGENTS.md"
}

agents_layer() {
  printf '\n===== %s: %s =====\n' "$1" "$2"
}

agents_layers() {
  local root=$1 target dir rel label file part
  shift
  local -a globals=()
  while [ $# -gt 0 ]; do
    case "$1" in
      --global)
        [ $# -ge 2 ] && [ -f "$2" ] && [ -r "$2" ] || {
          echo "playbook-agents layers: --global needs a readable file." >&2
          exit 2
        }
        globals+=("$2")
        shift 2
        ;;
      *) break ;;
    esac
  done
  [ $# -le 1 ] || {
    usage >&2
    exit 2
  }
  target=$(realpath -m -- "${1:-$root}")
  case "$target/" in
    "$root"/*) ;;
    *)
      echo "playbook-agents layers: $target is outside the project at $root." >&2
      exit 2
      ;;
  esac
  [ -d "$target" ] || target=$(dirname -- "$target")
  rel=${target#"$root"}
  label=${rel#/}
  [ -n "$label" ] || label=.
  echo "Instruction layers for $label, lowest precedence first. A later layer wins where it says something different."
  for file in "${globals[@]}"; do
    agents_layer global "$file"
    cat -- "$file"
  done
  agents_layer shared "playbook-agents show"
  agents_show "$root"
  for file in AGENTS.md CLAUDE.md; do
    if [ -f "$root/$file" ] && ! { [ "$file" = CLAUDE.md ] && [ "$root/CLAUDE.md" -ef "$root/AGENTS.md" ]; }; then
      agents_layer project "$file"
      cat -- "$root/$file"
    fi
  done
  dir=$root
  IFS=/ read -ra parts <<<"${rel#/}"
  for part in "${parts[@]}"; do
    [ -n "$part" ] || continue
    dir=$dir/$part
    if [ -f "$dir/AGENTS.md" ]; then
      agents_layer folder "${dir#"$root"/}/AGENTS.md"
      cat -- "$dir/AGENTS.md"
    fi
  done
  agents_layer lessons "settled positions of the playbook"
  jq -rs '.[] | select(.status != "retired") | "- \(.id). When: \(.when) Do: \(.do)"' "$PLAYBOOK_LESSONS"/*.json
}

root=$(agents_root)
case "${1:-}" in
  show) agents_show "$root" ;;
  rules) agents_text "$root" "$PLAYBOOK_AGENTS_RULES" ;;
  layers)
    shift
    agents_layers "$root" "$@"
    ;;
  init)
    agents_has "$root" '## Playbook' || agents_has "$root" '## Making changes' || agents_point "$root"
    ;;
  adopt)
    agents_has "$root" '## Playbook' || agents_point "$root"
    for heading in '## Checks' '## Decisions' '## Instructions and docs' '## Making changes' '## Reporting'; do
      if agents_has "$root" "$heading"; then
        printf 'AGENTS.md still has "%s". Delete what it copied from the playbook; keep only what is particular to this project, following playbook-agents rules.\n' "$heading"
      fi
    done
    ;;
  -h | --help) usage ;;
  *)
    usage >&2
    exit 2
    ;;
esac
