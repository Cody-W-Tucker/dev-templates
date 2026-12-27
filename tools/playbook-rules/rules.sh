usage() {
  cat >&2 <<'EOF'
Usage: playbook-rules COMMAND

  status [--tsv]       each playbook rule for this project's languages, on or off, and
                       each rule of the project's own
  init LANGUAGE ...    name the languages whose baseline a new project takes, in
                       checks/playbook.yml; once that file exists it does nothing
  add [LANGUAGE ...]   take the baseline for more languages; with none, every language
                       in this project that the playbook has rules for
  off ID REASON ...    switch a playbook rule off here, saying why
  on ID                switch a playbook rule back on
  migrate              move a project that carries copies of the playbook's rules onto
                       checks/playbook.yml, deleting the copies it never changed
EOF
  exit 2
}

if ! root=$(git rev-parse --show-toplevel 2>/dev/null); then
  if [ "${1:-}" = init ]; then
    echo "playbook-rules: not in a Git repository, so no baseline was named." >&2
    exit 0
  fi
  echo "playbook-rules: run it inside the project's Git repository." >&2
  exit 2
fi
cd "$root"
exec 9>"$(git rev-parse --git-path playbook-rules.lock)"
flock 9

local_tests=checks/tests
legacy_config=checks/sgconfig.yml

if [ "${1:-}" = init ] && { [ -f "$baseline_declaration" ] || [ -f "$legacy_config" ]; }; then
  exit 0
fi

if ! declaration_readable "$baseline_declaration"; then
  echo "playbook-rules: $baseline_declaration has no readable languages list, so nothing was changed. Write languages: with one '- name' line per language." >&2
  exit 1
fi

declare -A upstream
declare -A upstream_languages
declare -A here
while read -r file; do
  [ -n "$file" ] || continue
  upstream[$(rule_id "$file")]=$file
  upstream_languages[$(rule_language "$file")]=1
done < <(rule_files "$PLAYBOOK_RULES")
while read -r file; do
  [ -n "$file" ] && here[$(rule_id "$file")]=$file
done < <(local_rule_files)

declare -a languages=()
declare -A off=()
declare -A off_hash=()
mapfile -t languages < <(declared_languages)
while IFS= read -r line; do
  [ -n "$line" ] || continue
  id=${line%%$'\t'*}
  rest=${line#*$'\t'}
  hash=${rest##*$'\t'}
  reason=${rest%$'\t'*}
  if [ -n "$id" ]; then
    off[$id]=$reason
    [ -n "$hash" ] && off_hash[$id]=$hash
  fi
done < <(declared_off)

need_upstream() {
  if [ -z "${upstream[$1]:-}" ]; then
    echo "playbook-rules: the locked playbook has no rule $1." >&2
    exit 1
  fi
}

need_declaration() {
  if [ ! -f "$baseline_declaration" ] && [ -f "$legacy_config" ]; then
    echo "playbook-rules: this project still runs checks/sgconfig.yml without naming its baseline; run playbook-rules migrate first, so it names its baseline in $baseline_declaration." >&2
    exit 1
  fi
}

declared() {
  local language
  for language in "${languages[@]}"; do
    [ "$language" = "$1" ] && return 0
  done
  return 1
}

remove_copy() {
  local id=$1 test_file
  test_file=$(rule_test_of "$local_tests" "$id")
  rm -f "${here[$id]}"
  [ -z "$test_file" ] || rm -f "$test_file"
}

describe() {
  case "$1" in
    on) echo "runs from the locked playbook" ;;
    off) echo "off here: ${off[$2]}" ;;
    off-behind) echo "off here, and the playbook changed it since; review the reason against the new rule, then playbook-rules off $2 <reason> records it against this baseline, or playbook-rules on $2 turns it on" ;;
    off-untaken) echo "off here, but this project does not take its language; playbook-rules add $(rule_language "${upstream[$2]}") takes it first, or playbook-rules on $2 removes the line" ;;
    off-retired) echo "off here, and the locked playbook no longer has it; playbook-rules on $2 removes the line" ;;
    copy) echo "a copy of a playbook rule, which stops updates to it reaching this project; delete it with its tests, and send what it changes home with playbook-request-feature" ;;
    own) echo "this project's own rule" ;;
    missing) echo "a playbook rule for a language here that this project does not take; playbook-rules add $(rule_language "${upstream[$2]}") takes it" ;;
  esac
}

status() {
  local tsv=$1 id language project state
  project=" $(project_languages | tr '\n' ' ') "
  {
    for id in "${!here[@]}"; do
      if [ -n "${upstream[$id]:-}" ]; then state=copy; else state=own; fi
      printf '%s\t%s\t%s\t%s\n' "$state" "$id" "${here[$id]}" "$(describe "$state" "$id")"
    done
    for id in "${!upstream[@]}"; do
      [ -z "${here[$id]:-}" ] || continue
      language=$(rule_language "${upstream[$id]}")
      if [ -f "$baseline_declaration" ] && declared "$language"; then
        if [ -n "${off[$id]+set}" ]; then
          current_hash=$(rule_hash "${upstream[$id]}")
          recorded_hash=${off_hash[$id]:-}
          if [ "$recorded_hash" = "$current_hash" ]; then state=off; else state="off-behind"; fi
        else state=on; fi
      elif [ -n "${off[$id]+set}" ]; then
        state="off-untaken"
      elif [[ "$project" == *" $language "* ]]; then
        state=missing
      else
        continue
      fi
      printf '%s\t%s\t%s\t%s\n' "$state" "$id" "-" "$(describe "$state" "$id")"
    done
    for id in "${!off[@]}"; do
      [ -z "${upstream[$id]:-}" ] || continue
      printf 'off-retired\t%s\t%s\t%s\n' "$id" "$baseline_declaration" "$(describe off-retired "$id")"
    done
  } | sort -t "$(printf '\t')" -k2,2 | if [ "$tsv" = true ]; then cat; else column -t -s "$(printf '\t')"; fi
}

add_languages() {
  local language added=() unknown=0
  for language in "$@"; do
    language=$(tr '[:upper:]' '[:lower:]' <<<"$language")
    if [ -z "${upstream_languages[$language]:-}" ]; then
      echo "playbook-rules: the locked playbook has no rules for $language; write this project's own in checks/rules." >&2
      unknown=1
      continue
    fi
    declared "$language" && continue
    languages+=("$language")
    added+=("$language")
  done
  if [ "${#added[@]}" -eq 0 ]; then
    [ "$unknown" -eq 0 ] || return 1
    return 0
  fi
  write_declaration languages off off_hash
  echo "$baseline_declaration takes the playbook's rules for ${added[*]}"
  [ "$unknown" -eq 0 ]
}

switch_off() {
  local id=$1 language
  shift
  need_upstream "$id"
  if [ -n "${here[$id]:-}" ]; then
    echo "playbook-rules: this project carries a copy of $id in ${here[$id]}; delete it with its tests first." >&2
    exit 1
  fi
  language=$(rule_language "${upstream[$id]}")
  if ! declared "$language"; then
    echo "playbook-rules: $id is a $language rule, but $baseline_declaration does not take $language, so switching it off changes nothing; playbook-rules add $language takes it first." >&2
    exit 1
  fi
  if [ "$#" -eq 0 ] || [ -z "${*//[[:space:]]/}" ]; then
    echo "playbook-rules: say why $id is off here, so the next agent and the playbook can read the choice." >&2
    exit 2
  fi
  if [[ "$*" == *$'\n'* || "$*" == *$'\t'* ]]; then
    echo "playbook-rules: say why $id is off here on one line without tabs, so every off entry keeps its own line in $baseline_declaration and status --tsv keeps one column per field." >&2
    exit 2
  fi
  off[$id]="$*"
  off_hash[$id]=$(rule_hash "${upstream[$id]}")
  write_declaration languages off off_hash
  echo "switched $id off in $baseline_declaration"
}

switch_on() {
  local id=$1
  if [ -z "${off[$id]+set}" ]; then
    echo "playbook-rules: $id is not switched off in $baseline_declaration." >&2
    exit 1
  fi
  unset 'off[$id]'
  unset 'off_hash[$id]'
  write_declaration languages off off_hash
  echo "switched $id back on"
}

migrate() {
  local id reason language removed=0 kept=0 stamped test_file recorded_tests test_changed
  local -A carried=()
  if [ -f "$baseline_declaration" ]; then
    echo "playbook-rules: $baseline_declaration already names this project's baseline." >&2
    exit 0
  fi
  for id in "${!here[@]}"; do
    stamped=$(rule_meta "${here[$id]}" playbook)
    if [ -z "$stamped" ] && [ -z "${upstream[$id]:-}" ]; then
      continue
    fi
    carried[$id]=1
    if [ -n "${upstream[$id]:-}" ]; then
      language=$(rule_language "${upstream[$id]}")
      declared "$language" || languages+=("$language")
    fi
  done
  for id in $(printf '%s\n' "${!carried[@]}" | sort); do
    reason=$(rule_meta "${here[$id]}" disabled)
    stamped=$(rule_meta "${here[$id]}" playbook)
    test_changed=false
    if [ -d "$local_tests" ] && [ "$(grep -rlx --include='*.yml' --include='*.yaml' "id: $id" "$local_tests" | wc -l || true)" -gt 1 ]; then test_changed=true; fi
    if [ -f "$local_tests/__snapshots__/$id-snapshot.yml" ]; then test_changed=true; fi
    test_file=$(rule_test_of "$local_tests" "$id")
    if [ -n "${upstream[$id]:-}" ] && [ -n "$test_file" ]; then
      recorded_tests=$(rule_meta "${here[$id]}" playbook-tests)
      if [ -n "$recorded_tests" ]; then
        if [ "$(sha256sum "$test_file" | cut -c1-16)" != "$recorded_tests" ]; then test_changed=true; fi
      elif [ -f "$(rule_test_path "$PLAYBOOK_RULES" "$PLAYBOOK_TESTS" "${upstream[$id]}")" ]; then
        if ! cmp -s "$test_file" "$(rule_test_path "$PLAYBOOK_RULES" "$PLAYBOOK_TESTS" "${upstream[$id]}")"; then test_changed=true; fi
      else
        test_changed=true
      fi
    fi
    if [ -z "${upstream[$id]:-}" ]; then
      echo "kept ${here[$id]}: the playbook retired it; delete it with its tests, or remove metadata.playbook to keep it as this project's own"
      kept=$((kept + 1))
    elif $test_changed; then
      echo "kept ${here[$id]}: it changed here, and playbook-lint refuses it until it goes; send the change home with playbook-request-feature, then delete it with its tests"
      kept=$((kept + 1))
    elif [ -n "$reason" ]; then
      off[$id]=$reason
      off_hash[$id]=${stamped:-$(rule_hash "${upstream[$id]}")}
      remove_copy "$id"
      removed=$((removed + 1))
    elif [ "$(rule_hash "${here[$id]}")" = "${stamped:-$(rule_hash "${upstream[$id]}")}" ]; then
      remove_copy "$id"
      removed=$((removed + 1))
    else
      echo "kept ${here[$id]}: it changed here, and playbook-lint refuses it until it goes; send the change home with playbook-request-feature, then delete it with its tests"
      kept=$((kept + 1))
    fi
  done
  for id in $(printf '%s\n' "${!upstream[@]}" | sort); do
    [ -z "${here[$id]:-}" ] || continue
    declared "$(rule_language "${upstream[$id]}")" || continue
    off[$id]="not carried when this project moved off copies of the playbook's rules"
    off_hash[$id]=$(rule_hash "${upstream[$id]}")
    echo "switched $id off, because this project did not carry it; playbook-rules on $id turns it on"
  done
  write_declaration languages off off_hash
  if [ -f "$legacy_config" ] && [ -z "$(local_rule_files)" ] &&
    [ "$(cat "$legacy_config")" = "$(printf 'ruleDirs:\n  - rules\ntestConfigs:\n  - testDir: tests')" ]; then
    rm "$legacy_config"
  fi
  find checks -depth -type d -empty -delete 2>/dev/null || true
  echo "removed $removed copied rule(s), kept $kept changed copy(ies); $baseline_declaration now names the baseline"
}

[ "$#" -ge 1 ] || usage
command=$1
shift
case "$command" in
  status)
    tsv=false
    if [ "${1:-}" = --tsv ]; then
      tsv=true
    fi
    status "$tsv"
    ;;
  init)
    [ "$#" -ge 1 ] || usage
    add_languages "$@"
    ;;
  add)
    need_declaration
    if [ "$#" -eq 0 ]; then
      mapfile -t wanted < <(project_languages | while read -r language; do
        [ -n "${upstream_languages[$language]:-}" ] && echo "$language"
      done) || true
      set -- "${wanted[@]}"
    fi
    add_languages "$@"
    ;;
  off)
    [ "$#" -ge 2 ] || usage
    need_declaration
    switch_off "$@"
    ;;
  on)
    [ "$#" -eq 1 ] || usage
    switch_on "$1"
    ;;
  migrate)
    [ "$#" -eq 0 ] || usage
    migrate
    ;;
  *) usage ;;
esac
