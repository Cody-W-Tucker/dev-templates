cd "$PLAYBOOK_CHECKS"
ast-grep test --skip-snapshot-tests
status=0
while read -r file; do
  if [ -z "$(rule_meta "$file" lesson)" ]; then
    echo "checks/$file has no metadata.lesson, so a project cannot tell which lesson it carries or send a change to it home." >&2
    status=1
  fi
  if [ -n "$(rule_meta "$file" playbook)" ]; then
    echo "checks/$file carries metadata.playbook; playbook-rules stamps it when a project copies the rule, so the master never does." >&2
    status=1
  fi
done < <(rule_files rules)
baseline_declaration=$(mktemp)
while IFS='|' read -r text expected; do
  printf '%b' "$text" >"$baseline_declaration"
  if declaration_readable "$baseline_declaration"; then
    got=$(declared_languages | paste -sd ' ' -)
  else
    got=refused
  fi
  if [ "$got" != "$expected" ]; then
    echo "A declaration written '$text' gave '$got', not '$expected'." >&2
    status=1
  fi
done <<'EOF'
languages:\n  - bash\n  - nix\n|bash nix
languages: [bash, nix]\n|bash nix
languages: [bash, nix] # why\n|bash nix
languages: [bash # why]\n|refused
languages: [bash nix]\n|refused
languages:\n  - bash\nlanguages:\n  - nix\n|refused
languages:\n\nlanguages:\n  - bash\n|refused
languages: [bash]\nlanguages: [nix]\n|refused
languages:\n|
languages: []\n|
languages: [\n  bash\n]\n|refused
languages: bash\n|refused
language:\n  - bash\n|refused
languages:\n bash\n|refused
languages:\n# note\n  - bash\n|bash
languages:\n  # note\n\n  - bash # why\n|bash
languages:\n- bash\n|bash
languages:\n  -bash\n|refused
languages:\n  - bash\noff:\n  - nix\n|bash
EOF
[ "$status" -eq 0 ] || exit "$status"
