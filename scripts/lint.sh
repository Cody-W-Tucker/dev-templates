fix=()
if [ "${1:-}" = --fix ]; then
  fix=(--update-all)
  shift
fi
if [ "$#" -eq 0 ]; then
  set -- .
fi
status=0
playbook_check_rules || status=$?
ast-grep scan --config "$(playbook_sgconfig)" "${fix[@]}" "$@" || status=$?
if grep -rnIE --exclude-dir=node_modules --exclude-dir=.git --exclude-dir=.direnv --exclude-dir=dist '(#|//|/[*])[[:space:]]*ast-grep-ignore' "$@"; then
  echo "ast-grep-ignore switches a playbook check off. Change the code so the check passes instead." >&2
  status=1
fi
exit "$status"
