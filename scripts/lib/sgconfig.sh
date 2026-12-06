playbook_project_root() {
  git rev-parse --show-toplevel 2>/dev/null || pwd -P
}

playbook_sgconfig() {
  local checks rules config
  checks="$(playbook_project_root)/checks"
  rules="$checks/rules"
  if [ -f "$checks/sgconfig.yml" ]; then
    if [ -d "$rules" ]; then
      echo "$checks/sgconfig.yml"
    else
      echo "$PLAYBOOK_EMPTY_SGCONFIG"
    fi
  elif [ -z "$(rule_files "$rules")" ] || diff -rq "$rules" "$PLAYBOOK_RULES" >/dev/null 2>&1; then
    echo "$PLAYBOOK_SGCONFIG"
  else
    config=$(mktemp -t playbook-sgconfig.XXXXXX.yml)
    printf 'ruleDirs:\n  - %s\n  - %s\n' "$PLAYBOOK_RULES" "$rules" >"$config"
    echo "$config"
  fi
}

playbook_check_rules() {
  local root rules tests file severity reason enabled=0 config output snapshotted status=0
  root=$(playbook_project_root)
  rules="$root/checks/rules"
  tests="$root/checks/tests"
  while read -r file; do
    [ -n "$file" ] || continue
    severity=$(rule_severity "$file")
    reason=$(rule_meta "$file" disabled)
    if [ "$severity" = off ] && [ -z "$reason" ]; then
      echo "${file#"$root"/}: severity off switches the rule off without saying why. Add metadata.disabled with the reason this project does not want it, so the next agent and the playbook can read the choice." >&2
      status=1
    elif [ -n "$reason" ] && [ "$severity" != off ]; then
      echo "${file#"$root"/}: metadata.disabled says the rule is off, but its severity is ${severity:-unset}. Set severity: off, or remove disabled to turn it back on." >&2
      status=1
    elif [ "$severity" != off ]; then
      enabled=1
    fi
  done < <(rule_files "$rules")
  if [ "$enabled" -eq 1 ] && [ -d "$tests" ]; then
    config=$(mktemp -t playbook-sgtest.XXXXXX.yml)
    printf 'ruleDirs:\n  - %s\ntestConfigs:\n  - testDir: %s\n' "$rules" "$tests" >"$config"
    if ! output=$(ast-grep test --skip-snapshot-tests --config "$config" 2>&1); then
      if ! grep -q 'No test cases were run' <<<"$output" || grep -q 'matched no rule' <<<"$output"; then
        printf '%s\n' "$output" >&2
        echo "A rule in checks/rules no longer passes its tests in checks/tests. Fix the rule or the cases; a test whose rule was deleted goes with it." >&2
        status=1
      fi
    fi
    snapshotted=$(find "$tests/__snapshots__" -maxdepth 1 -type f -name '*-snapshot.yml' 2>/dev/null |
      sed 's|.*/||; s/-snapshot\.yml$//; s/[][\\.^$*+?(){}|]/\\&/g' | paste -sd '|' -)
    if [ -n "$snapshotted" ] && ! output=$(ast-grep test --config "$config" --filter "^($snapshotted)$" 2>&1); then
      printf '%s\n' "$output" >&2
      echo "A rule's output no longer matches its snapshot in checks/tests/__snapshots__. Fix the rule, or, when the new output is right, update the snapshot with ast-grep test --config checks/sgconfig.yml --update-all." >&2
      status=1
    fi
  fi
  return "$status"
}
