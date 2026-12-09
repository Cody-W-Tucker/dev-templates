integration_files() {
  local file
  for file in "$PLAYBOOK_INTEGRATIONS"/*.json; do
    [ -e "$file" ] || continue
    jq -e '.status != "retired"' "$file" >/dev/null && printf '%s\n' "$file"
  done
}

integration_field() {
  jq -r --arg field "$2" '.[$field] // empty' "$1"
}

integration_args() {
  jq -r --arg field "$2" '.[$field] // [] | .[]' "$1"
}

integration_applies() {
  local file target
  file=$1
  target=$(jq -r '.applies.file' "$file")
  [ -f "$target" ] && jq -e "$(jq -r '.applies.jq' "$file")" "$target" >/dev/null 2>&1
}

integration_skill_dir() {
  local file program skill bin
  file=$1
  program=$(integration_field "$file" program)
  skill=$(integration_field "$file" skill)
  [ -n "$skill" ] || return 1
  bin=$(command -v "$program" 2>/dev/null) || return 1
  [ -d "$(dirname "$bin")/../share/skills/$skill" ] || return 1
  printf '%s\n' "$(dirname "$(dirname "$bin")")/share/skills/$skill"
}
