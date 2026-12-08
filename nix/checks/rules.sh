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

cd "$TMPDIR"
git init -q plain
(
  cd plain
  printf 'export const a = 1;\n' >a.ts
  git add a.ts
  playbook-rules init typescript
  test ! -e checks/rules/nextjs
  test -n "$(find checks/rules/typescript -name '*.yml')"
  if playbook-rules status --tsv | grep -q $'\tnextjs-'; then
    echo "playbook-rules offered framework rules to a project that never named the framework" >&2
    exit 1
  fi
  playbook-rules add nextjs
  test -n "$(find checks/rules/nextjs -name '*-typescript.yml')"
  test -z "$(find checks/rules/nextjs -name '*-tsx.yml')"
)
git init -q framework
(
  cd framework
  playbook-rules init typescript nextjs
  test -n "$(find checks/rules/nextjs -name '*-typescript.yml')"
  test -z "$(find checks/rules/nextjs -name '*-tsx.yml')"
)

cd "$TMPDIR"
git init -q fit
cd fit
mkdir -p checks/rules checks/tests docs vendored .agents/skills/demo
printf 'ruleDirs:\n  - rules\ntestConfigs:\n  - testDir: tests\n' >checks/sgconfig.yml
sed 's/^language: nix$/language: nix\nignores: ["vendored\/**"]/' "$PLAYBOOK_CHECKS/rules/nix/no-comments-nix.yml" >checks/rules/no-comments-nix.yml
cp "$PLAYBOOK_CHECKS/tests/nix/no-comments-nix-test.yml" checks/tests/
printf '# a comment\necho hi\n' >script.sh
printf '{ }\n' >probe.nix
directive=ast-grep-ignore
printf 'Never write # %s in code.\n' "$directive" >docs/lint.md
printf '# %s\n' "$directive" >.agents/skills/demo/SKILL.md
printf '{ a = 1; /* %s */ }\n' "$directive" >vendored/upstream.nix
git add .
output=$(playbook-fit)
[[ "$output" == *"covered  nix"* ]]
[[ "$output" == *"open     bash (this project does not load the playbook's no-comments-bash"* ]]
playbook-lint
ast-grep test --config checks/sgconfig.yml --update-all >/dev/null
test -s checks/tests/__snapshots__/no-comments-nix-snapshot.yml
playbook-lint
sed -i '0,/start: [0-9]*/s//start: 999/' checks/tests/__snapshots__/no-comments-nix-snapshot.yml
if output=$(playbook-lint 2>&1); then
  echo "playbook-lint passed a rule whose output no longer matches its snapshot" >&2
  exit 1
fi
[[ "$output" == *"no longer matches its snapshot"* ]]
rm -r checks/tests/__snapshots__
printf '{ a = 1; }\n# %s\n' "$directive" >banned.nix
if output=$(playbook-lint 2>&1); then
  echo "playbook-lint let an ast-grep-ignore through in a file a rule checks" >&2
  exit 1
fi
[[ "$output" == *"banned.nix:2:"* ]]
[[ "$output" != *"docs/lint.md:1:"* && "$output" != *"vendored/upstream.nix:1:"* ]]
rm banned.nix

printf '# kept\n{ }\n' >probe.nix
ledger=$TMPDIR/ledger.json
playbook-comments inventory probe.nix >"$ledger"
jq -e 'length == 1 and .[0].kept == null' "$ledger" >/dev/null
jq '.[0] += {outcome: "decision", where: "docs/missing.md", kept: "Kept in the decisions."}' "$ledger" >"$ledger.new"
if output=$(playbook-comments verify "$ledger.new" 2>&1); then
  echo "playbook-comments accepted a where that resolves nowhere" >&2
  exit 1
fi
[[ "$output" == *"no file in the project"* ]]
jq '.[0] += {outcome: "decision", where: "memory: decision-42", kept: ""}' "$ledger" >"$ledger.new"
if playbook-comments verify "$ledger.new" 2>/dev/null; then
  echo "playbook-comments accepted a decision that says nothing about what was kept" >&2
  exit 1
fi
for where in "memory: decision-42" "docs/lint.md:1" "docs/lint.md#lint" "https://example.org/issues/1"; do
  jq --arg where "$where" '.[0] += {outcome: "decision", where: $where, kept: "Nix files carry no comments."}' "$ledger" >"$ledger.new"
  playbook-comments verify "$ledger.new" >/dev/null
done
playbook-comments show "$ledger.new" | grep -q 'kept    | Nix files carry no comments.'
