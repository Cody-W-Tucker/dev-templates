if ! root=$(git rev-parse --show-toplevel 2>/dev/null); then
  echo "playbook-fit: run it inside the project's Git repository." >&2
  exit 2
fi
cd "$root"

languages=$(project_languages)
if [ -z "$languages" ]; then
  echo "playbook-fit: no source files in Git that any lesson could apply to."
  exit 0
fi

declare -A covered
declare -A example
declare -A upstream
lessons=()
groups=" $(local_rule_groups | tr '\n' ' ') "
upstream_rules=()
for rule in $(rule_files "$PLAYBOOK_RULES"); do
  rule_group_wanted "$rule" "$PLAYBOOK_RULES" "$groups" || continue
  upstream_rules+=("$rule")
  upstream["$(lesson_of_rule "$rule") $(rule_language "$rule")"]=$(rule_id "$rule")
done
for rule in "${upstream_rules[@]}" $(rule_files checks/rules) $(active_rule_files); do
  lesson=$(lesson_of_rule "$rule")
  if [ -z "${example[$lesson]:-}" ]; then
    lessons+=("$lesson")
    example[$lesson]=$rule
  fi
done
for rule in $(active_rule_files); do
  lesson=$(lesson_of_rule "$rule")
  covered[$lesson]="${covered[$lesson]:-} $(rule_language "$rule") "
done

open=0
for lesson in "${lessons[@]}"; do
  echo "lesson $lesson"
  for language in $languages; do
    if [[ "${covered[$lesson]:-}" == *" $language "* ]]; then
      echo "  covered  $language"
      continue
    fi
    open=$((open + 1))
    if [ -n "${upstream["$lesson $language"]:-}" ]; then
      echo "  open     $language (this project does not load the playbook's ${upstream["$lesson $language"]}; playbook-rules add ${upstream["$lesson $language"]} brings it in)"
    else
      echo "  open     $language"
    fi
  done
done

if [ "$open" -eq 0 ]; then
  printf '\nEvery lesson has a rule for every language in this project.\n'
  exit 0
fi

printf '\n%s open pair(s). For each, decide whether the lesson applies to that language here; where it does, write its rule from the reference below.\n' "$open"
for lesson in "${lessons[@]}"; do
  rule=${example[$lesson]}
  if [[ "$rule" == "$PLAYBOOK_RULES"/* ]]; then
    test_file=$(rule_test_path "$PLAYBOOK_RULES" "$PLAYBOOK_TESTS" "$rule")
  else
    test_file=$(rule_test_of checks/tests "$(rule_id "$rule")")
  fi
  printf '\n--- reference rule for %s: %s\n' "$lesson" "$(basename "$rule")"
  cat "$rule"
  if [ -n "$test_file" ] && [ -f "$test_file" ]; then
    printf '\n--- its tests: %s\n' "$(basename "$test_file")"
    cat "$test_file"
  fi
done
