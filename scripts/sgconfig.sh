playbook_sgconfig() {
  local root project_rules config
  if root=$(git rev-parse --show-toplevel 2>/dev/null) && [ -d "$root/checks/rules" ]; then
    project_rules=$(cd "$root/checks/rules" && pwd -P)
    if [ "$project_rules" != "$(cd "$PLAYBOOK_RULES" && pwd -P)" ] && ! diff -rq "$project_rules" "$PLAYBOOK_RULES" >/dev/null 2>&1; then
      config=$(mktemp -t playbook-sgconfig.XXXXXX.yml)
      printf 'ruleDirs:\n  - %s\n  - %s\n' "$PLAYBOOK_RULES" "$project_rules" >"$config"
      echo "$config"
      return
    fi
  fi
  echo "$PLAYBOOK_SGCONFIG"
}
