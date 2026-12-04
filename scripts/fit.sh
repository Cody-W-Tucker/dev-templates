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
lessons=()
for rule in $(rule_files "$PLAYBOOK_RULES") $(rule_files checks/rules); do
  lesson=$(lesson_of_rule "$rule")
  language=$(rule_language "$rule")
  if [ -z "${example[$lesson]:-}" ]; then
    lessons+=("$lesson")
    example[$lesson]=$rule
  fi
  covered[$lesson]="${covered[$lesson]:-} $language "
done

open=0
for lesson in "${lessons[@]}"; do
  echo "lesson $lesson"
  for language in $languages; do
    if [[ "${covered[$lesson]}" == *" $language "* ]]; then
      echo "  covered  $language"
      continue
    fi
    open=$((open + 1))
    echo "  open     $language"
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
