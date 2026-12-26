status=0
read -ra skill_dirs <<<"$PLAYBOOK_SKILLS"
mapfile -d '' skill_files < <(find "${skill_dirs[@]}" -name '*.md' -print0)

check_agents_file() {
  local name=$1 file=$2 source copied label
  shift 2
  while IFS=$'\t' read -r line text; do
    echo "$name:$line gives a delivery step outside a \"When you start a change for the person:\" paragraph, so a pipeline step reading it cannot tell it is not for it: $text" >&2
    status=1
  done < <(delivery_lines "$file")
  for source in "$@"; do
    copied=$(shared_prose_matches "$source" "$file")
    if [ "${copied%%$'\t'*}" -gt 0 ]; then
      label=starter/agents/AGENTS.md
      if [ "$source" != "$PLAYBOOK_AGENTS" ]; then
        case "$source" in
          */skills/*) label=skills/${source#*/skills/} ;;
          *) label=$(basename "$source") ;;
        esac
      fi
      echo "$name copies text from $label (lines ${copied#*$'\t'}). Name the shared instructions or the skill instead, so the copy cannot drift." >&2
      status=1
    fi
  done
}

while IFS= read -r -d '' file; do
  check_agents_file "${file#./}" "$file" "$PLAYBOOK_AGENTS" "${skill_files[@]}"
done < <(find . -name AGENTS.md -print0)

exit "$status"
