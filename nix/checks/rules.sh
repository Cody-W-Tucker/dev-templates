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
[ "$status" -eq 0 ] || exit "$status"

cd "$TMPDIR"
git init -q project
(
  cd project
  printf '# fixture\n{}\n' >probe.nix
  playbook-rules init nix
  output=$(playbook-lint probe.nix 2>&1) || true
  [[ "$output" == *'error[no-comments-nix]'* ]]
  git add .
  git rm -rqf checks/rules checks/tests
  git -c user.name=Playbook -c user.email=playbook@example.invalid commit -qm 'Keep no rules'
)
git clone -q project checkout
cd checkout
playbook-rules init nix
test ! -e checks/rules
playbook-lint probe.nix
