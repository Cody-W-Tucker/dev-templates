root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
cd "$root"
status=0
if ! report=$(playbook-lint 2>&1); then
  printf 'playbook-lint found problems; each message says what to write instead:\n%s\n' "$report"
  status=1
fi
if [ -f flake.nix ]; then
  files=$(git ls-files --others --exclude-standard 2>/dev/null || true)
  if [ -n "$files" ]; then
    [ "$status" -eq 0 ] || echo
    echo "New files git does not track, so the flake cannot see them. git add the ones that belong to the project, and delete or ignore the rest:"
    while IFS= read -r file; do
      printf '  %s\n' "$file"
    done <<<"$files"
    status=1
  fi
fi
exit "$status"
