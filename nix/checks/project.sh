set -euo pipefail

temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.org
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export PROJECT_TEST_LOG="$temp/api.log"
export PROJECT_TEST_RUN="$temp/run.log" PROJECT_TEST_SYNC="$temp/sync.log"
export PROJECT_TEST_RULE="$temp/rule.json"
export PROJECT_TEST_SETTINGS="$temp/settings.json"
export PROJECT_TEST_NIX="$temp/nix.log"
export PROJECT_TEST_STACK_LOG="$temp/stack.log"
export PROJECT_TEST_TEMP="$temp"
export PROJECT_TEST_ACTIONS="$temp/actions.json"
export PROJECT_TEST_WORKFLOW_PERMS="$temp/workflow-perms.json"
export PROJECT_TEST_CLASSIC="$temp/classic.json"
export PROJECT_TEST_EFFECTIVE_RULES="$temp/effective-rules.json"
export PROJECT_TEST_RULESETS="$temp/rulesets.json"
export PROJECT_TEST_PULLS="$temp/pulls.json"
export PROJECT_TEST_CHECKS="$temp/checks.json"
export PROJECT_TEST_REMOTE_WORKFLOWS="$temp/remote-workflows"
export XDG_CONFIG_HOME="$temp/config"
mkdir -p "$XDG_CONFIG_HOME/worktrunk"
printf 'worktree-path = "{{ repo_path }}.worktrees/{{ branch }}"\n' >"$XDG_CONFIG_HOME/worktrunk/config.toml"
printf '{"default_branch":"trunk","allow_squash_merge":true,"delete_branch_on_merge":false,"allow_merge_commit":false,"allow_rebase_merge":false}\n' >"$PROJECT_TEST_SETTINGS"
printf '{"enabled":true,"allowed_actions":"all","sha_pinning_required":false}\n' >"$PROJECT_TEST_ACTIONS"
printf '{"default_workflow_permissions":"read","can_approve_pull_request_reviews":false}\n' >"$PROJECT_TEST_WORKFLOW_PERMS"
mkdir -p "$PROJECT_TEST_REMOTE_WORKFLOWS"
printf 'name: Test\non: [push]\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps: [{uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262}]\n' >"$PROJECT_TEST_REMOTE_WORKFLOWS/test.yml"

cli=$1
test "$("$cli" eval --raw -E '"two words"')" = "two words"
if "$cli" eval -E 'throw "evaluation failed"' 2>"$temp/eval.err"; then
  exit 1
fi
grep -q 'evaluation failed' "$temp/eval.err"
mkdir "$temp/bin"
{
  printf '#!%s\n' "$BASH"
  printf '%s\n' 'if [ "$2" = sync ]; then echo sync >>"$PROJECT_TEST_SYNC"; exit 1; fi'
  printf '%s\n' 'printf "%s\n" "$@" >"$PROJECT_TEST_RUN"'
} >"$temp/bin/no-mistakes"
chmod +x "$temp/bin/no-mistakes"
gh-stack() {
  printf '%s %s\n' "$GH_REPO" "$*" >>"$PROJECT_TEST_STACK_LOG"
  if [ "${1-}" = merge ]; then touch "$PROJECT_TEST_TEMP/stack-merged"; fi
}
export -f gh-stack
{
  printf '#!%s\n' "$BASH"
  printf '%s\n' 'case "${!#}" in' \
    '  git-upload-pack*) exec git-upload-pack "$PROJECT_TEST_ORIGIN" ;;' \
    '  git-receive-pack*) exec git-receive-pack "$PROJECT_TEST_ORIGIN" ;;' \
    'esac' 'exit 1'
} >"$temp/bin/ssh"
chmod +x "$temp/bin/ssh"
export PROJECT_TEST_ORIGIN="$temp/origin.git" GIT_SSH_COMMAND="$temp/bin/ssh"
export PATH="$temp/bin:$PATH"

project() { "$cli" "$@"; }
refuse() {
  if "$@"; then
    printf 'Expected refusal: %s\n' "$*" >&2
    exit 1
  fi
}
gh() { return 1; }
export -f gh

git init -q --bare -b trunk "$temp/origin.git"
git clone -q "$temp/origin.git" "$temp/repo"
cd "$temp/repo"
git commit -q --allow-empty -m base
git push -q origin HEAD
base=$(git rev-parse HEAD)
git commit -q --allow-empty -m local-only

refuse project start trunk
refuse project start --bad
refuse project start feat/empty --from ''
refuse project start feat/empty --from '' --from trunk
refuse git show-ref --verify --quiet refs/heads/feat/empty
PROJECT_OWNER=worker-1 project start feat/test
worktree="$temp/repo.worktrees/feat/test"
test "$(git -C "$worktree" rev-parse HEAD)" = "$base"
test "$(git symbolic-ref --short HEAD)" = trunk
refuse git -C "$worktree" config --get branch.feat/test.merge
refuse project start feat/worker --from missing-branch
refuse project start feat/test --from feat/test
test "$(git -C "$worktree" config --local --get branch.feat/test.projectStackBase)" = "$base"
project guide >"$temp/guide.out"
grep -q '`stack`' "$temp/guide.out"
project guide stack >"$temp/guide.out"
grep -q 'project stack restack' "$temp/guide.out"
refuse project guide goal
project start feat/worker --from feat/test
worker_worktree="$temp/repo.worktrees/feat/worker"
test "$(git -C "$worker_worktree" rev-parse HEAD)" = "$base"
test "$(git -C "$worker_worktree" config --local --get branch.feat/worker.projectStackParent)" = feat/test
refuse git -C "$worker_worktree" config --get branch.feat/worker.merge
(cd "$worker_worktree" && project stack) >"$temp/stack.out"
grep -qx 'Stack: feat/test -> feat/worker' "$temp/stack.out"
(cd "$worktree" && project stack) >"$temp/stack.out"
grep -qx 'Above: feat/worker' "$temp/stack.out"
printf 'worker\n' >"$worker_worktree/worker.txt"
git -C "$worker_worktree" add worker.txt
git -C "$worker_worktree" commit -qm worker
(cd "$worker_worktree" && refuse project ship "worker intent" 2>"$temp/worker-ship.err")
grep -q "Ship feat/test first" "$temp/worker-ship.err"
test ! -e "$PROJECT_TEST_RUN"
(cd "$worktree" && refuse project stack restack feat/worker 2>"$temp/loop.err")
grep -q "restacking would make a loop" "$temp/loop.err"
printf 'lower\n' >"$worktree/lower.txt"
git -C "$worktree" add lower.txt
git -C "$worktree" commit -qm lower
(cd "$worker_worktree" && project stack restack)
test -f "$worker_worktree/lower.txt"
test "$(git -C "$worker_worktree" rev-parse HEAD~1)" = "$(git -C "$worktree" rev-parse HEAD)"
project start feat/abort
abort_worktree="$temp/repo.worktrees/feat/abort"
printf 'conflicting lower\n' >"$abort_worktree/lower.txt"
git -C "$abort_worktree" add lower.txt
git -C "$abort_worktree" commit -qm conflicting
test "$(git -C "$abort_worktree" config --local --get branch.feat/abort.projectStackBase)" = "$base"
(cd "$abort_worktree" && refuse project stack restack feat/test 2>"$temp/abort.err")
grep -q "Restacking feat/abort onto feat/test conflicts" "$temp/abort.err"
git -C "$abort_worktree" rebase --abort
test "$(git -C "$abort_worktree" config --local --get branch.feat/abort.projectStackBase)" = "$base"
refuse git -C "$abort_worktree" config --get branch.feat/abort.projectStackParent
test "$(git -C "$abort_worktree" rev-parse HEAD~1)" = "$base"
(cd "$abort_worktree" && refuse project stack restack feat/test 2>"$temp/abort.err")
git -C "$abort_worktree" rebase --abort
git -C "$abort_worktree" reset -q --soft HEAD~1
git -C "$abort_worktree" rm -q --cached lower.txt
rm "$abort_worktree/lower.txt"
printf 'abort\n' >"$abort_worktree/abort.txt"
git -C "$abort_worktree" add abort.txt
git -C "$abort_worktree" commit -qm abort
(cd "$abort_worktree" && project stack restack feat/test)
test "$(git -C "$abort_worktree" rev-parse HEAD~1)" = "$(git -C "$worktree" rev-parse HEAD)"
test "$(git -C "$abort_worktree" config --local --get branch.feat/abort.projectStackBase)" = "$(git -C "$worktree" rev-parse HEAD)"
test "$(git -C "$abort_worktree" config --local --get branch.feat/abort.projectStackParent)" = feat/test
repo_trunk=$(git -C "$temp/repo" rev-parse HEAD)
printf 'trunk abort\n' >"$temp/repo/abort.txt"
git -C "$temp/repo" add abort.txt
git -C "$temp/repo" commit -qm "trunk abort"
git -C "$temp/repo" push -q origin trunk
git -C "$temp/repo" reset -q --hard "$repo_trunk"
(cd "$abort_worktree" && refuse project stack restack trunk 2>"$temp/abort.err")
grep -q "Restacking feat/abort onto trunk conflicts" "$temp/abort.err"
git -C "$abort_worktree" rebase --abort
test "$(git -C "$abort_worktree" config --local --get branch.feat/abort.projectStackParent)" = feat/test
test "$(git -C "$abort_worktree" config --local --get branch.feat/abort.projectStackBase)" = "$(git -C "$worktree" rev-parse HEAD)"
test "$(git -C "$abort_worktree" rev-parse HEAD~1)" = "$(git -C "$worktree" rev-parse HEAD)"
git -C "$temp/repo" push -q -f origin "$base:trunk"
wt -C "$temp/repo" remove --foreground --no-hooks --yes -D feat/abort
test_tip=$(git -C "$worktree" rev-parse HEAD)
project start feat/continue --from feat/test
continue_worktree="$temp/repo.worktrees/feat/continue"
printf 'continue lower\n' >"$continue_worktree/lower.txt"
git -C "$continue_worktree" add lower.txt
git -C "$continue_worktree" commit -qm continuing
printf 'test newer\n' >"$worktree/lower.txt"
git -C "$worktree" add lower.txt
git -C "$worktree" commit -qm "test newer"
(cd "$continue_worktree" && refuse project stack restack feat/test 2>"$temp/continue.err")
grep -q "re-run this same command with the same arguments" "$temp/continue.err"
printf 'merged lower\n' >"$continue_worktree/lower.txt"
git -C "$continue_worktree" add lower.txt
GIT_EDITOR=true git -C "$continue_worktree" rebase --continue
grep -qx 'merged lower' "$continue_worktree/lower.txt"
(cd "$continue_worktree" && project stack restack feat/test)
test "$(git -C "$continue_worktree" config --local --get branch.feat/continue.projectStackParent)" = feat/test
test "$(git -C "$continue_worktree" rev-parse HEAD~1)" = "$(git -C "$worktree" rev-parse HEAD)"
grep -qx 'merged lower' "$continue_worktree/lower.txt"
git -C "$worktree" reset -q --hard "$test_tip"
wt -C "$temp/repo" remove --foreground --no-hooks --yes -D feat/continue
project start feat/side
side_worktree="$temp/repo.worktrees/feat/side"
printf 'side\n' >"$side_worktree/side.txt"
git -C "$side_worktree" add side.txt
git -C "$side_worktree" commit -qm side
(cd "$side_worktree" && project stack restack feat/test)
test "$(git -C "$side_worktree" config --local --get branch.feat/side.projectStackParent)" = feat/test
test -f "$side_worktree/lower.txt"
test "$(git -C "$side_worktree" log -1 --format=%s)" = side
(cd "$side_worktree" && project stack restack trunk)
refuse git -C "$side_worktree" config --get branch.feat/side.projectStackParent
test ! -e "$side_worktree/lower.txt"
test -f "$side_worktree/side.txt"
wt -C "$temp/repo" remove --foreground --no-hooks --yes -D feat/side
git -C "$worktree" push -q origin feat/test
project start feat/unpushed
unpushed_worktree="$temp/repo.worktrees/feat/unpushed"
printf 'unpushed\n' >"$unpushed_worktree/unpushed.txt"
git -C "$unpushed_worktree" add unpushed.txt
git -C "$unpushed_worktree" commit -qm unpushed
project start feat/base-user
base_user_worktree="$temp/repo.worktrees/feat/base-user"
printf 'base user\n' >"$base_user_worktree/base-user.txt"
git -C "$base_user_worktree" add base-user.txt
git -C "$base_user_worktree" commit -qm "base user"
(cd "$base_user_worktree" && refuse project ship --base feat/test 2>"$temp/base-ship.err")
test ! -e "$PROJECT_TEST_RUN"
refuse git -C "$base_user_worktree" config --get branch.feat/base-user.projectStackParent
(cd "$base_user_worktree" && refuse project ship --base feat/unpushed "base user intent" 2>"$temp/base-ship.err")
grep -q "Ship feat/unpushed first" "$temp/base-ship.err"
refuse git -C "$base_user_worktree" config --get branch.feat/base-user.projectStackParent
test ! -e "$PROJECT_TEST_RUN"
wt -C "$temp/repo" remove --foreground --no-hooks --yes -D feat/unpushed
(cd "$base_user_worktree" && project ship --base feat/test "base user intent")
test "$(git -C "$base_user_worktree" rev-parse HEAD~1)" = "$(git -C "$worktree" rev-parse HEAD)"
test "$(git -C "$base_user_worktree" config --local --get branch.feat/base-user.projectStackParent)" = feat/test
printf 'axi\nrun\n--base-branch\nfeat/test\n--intent\nbase user intent\n' >"$temp/expected"
cmp "$temp/expected" "$PROJECT_TEST_RUN"
rm "$PROJECT_TEST_RUN"
wt -C "$temp/repo" remove --foreground --no-hooks --yes -D feat/base-user
(cd "$worker_worktree" && project ship "worker intent")
printf 'axi\nrun\n--base-branch\nfeat/test\n--intent\nworker intent\n' >"$temp/expected"
cmp "$temp/expected" "$PROJECT_TEST_RUN"
rm "$PROJECT_TEST_RUN"
printf 'more\n' >"$worktree/more.txt"
git -C "$worktree" add more.txt
git -C "$worktree" commit -qm more
(cd "$worker_worktree" && refuse project ship "worker intent" 2>"$temp/worker-ship.err")
grep -q "feat/test has commits origin lacks" "$temp/worker-ship.err"
test ! -e "$PROJECT_TEST_RUN"
wt -C "$temp/repo" remove --foreground --no-hooks --yes -D feat/worker
test ! -e "$worker_worktree"
git -C "$worktree" push -q origin --delete feat/test
test -d "$temp/repo"
git show-ref --verify --quiet refs/heads/trunk
git -C "$worktree" reset -q --hard "$base"
refuse project ship "intent"
cd "$worktree"
touch untracked
refuse project ship "intent"
test ! -e "$PROJECT_TEST_RUN"
git add untracked
git commit -qm feature
git remote set-url origin git@github.com:owner/demo.git
export PROJECT_TEST_HEAD
printf 'pipeline\n' >doc.txt
git add doc.txt
git commit -qm "no-mistakes(document): pushed by the pipeline"
PROJECT_TEST_HEAD=$(git rev-parse HEAD)
git reset -q --hard HEAD~1
for command in guide start stack check ship status finish pr-workflow audit-workflow update-workflow docs-workflow protect; do
  for flag in --help -h; do
    project "$command" "$flag" | grep -q "^Usage: project $command"
  done
done
refuse project check --
refuse project check --flake '../outside'
report=$(project check -- printf '%s\n' 'two words' '$(exit 1)')
log=$(jq -er 'select(.status == 0) | .log' <<<"$report")
printf '%s\n' 'two words' '$(exit 1)' | cmp - "$log"
test "$(stat -c %a "$log")" = 600
status=0
report=$(project check -- bash -c 'echo "error: broken" >&2; seq 10000; exit 42' 2>"$temp/excerpt") || status=$?
test "$status" = 42
grep -qx 'error: broken' "$temp/excerpt"
log=$(jq -er 'select(.status == 42) | .log' <<<"$report")
grep -qx 10000 "$log"
refuse project pr-workflow main
project pr-workflow "$PROJECT_TEST_HEAD" |
  grep -qx "    uses: Cody-W-Tucker/dev-templates/.github/workflows/pr-gate.yml@$PROJECT_TEST_HEAD"
project pr-workflow "$PROJECT_TEST_HEAD" |
  grep -qx "    uses: Cody-W-Tucker/dev-templates/.github/workflows/verify.yml@$PROJECT_TEST_HEAD"
refuse project audit-workflow main
project audit-workflow "$PROJECT_TEST_HEAD" >"$temp/audit.yml"
grep -qx "    uses: Cody-W-Tucker/dev-templates/.github/workflows/protection.yml@$PROJECT_TEST_HEAD" "$temp/audit.yml"
grep -qx "      revision: $PROJECT_TEST_HEAD" "$temp/audit.yml"
grep -qx "      team: false" "$temp/audit.yml"
project audit-workflow "$PROJECT_TEST_HEAD" --team >"$temp/audit-team.yml"
grep -qx "      team: true" "$temp/audit-team.yml"
refuse project audit-workflow "$PROJECT_TEST_HEAD" --team extra
refuse project audit-workflow "$PROJECT_TEST_HEAD" --other
refuse project update-workflow main
project update-workflow "$PROJECT_TEST_HEAD" |
  grep -qx "    uses: Cody-W-Tucker/dev-templates/.github/workflows/update-inputs.yml@$PROJECT_TEST_HEAD"
refuse project docs-workflow main
project docs-workflow "$PROJECT_TEST_HEAD" |
  grep -qx "    uses: Cody-W-Tucker/dev-templates/.github/workflows/docs.yml@$PROJECT_TEST_HEAD"
project docs-workflow "$PROJECT_TEST_HEAD" |
  grep -qxF "      publish: \${{ github.event_name != 'pull_request' && github.ref == format('refs/heads/{0}', github.event.repository.default_branch) }}"
refuse project ship -x
refuse project ship --intent "Ship the thing"
test ! -e "$PROJECT_TEST_RUN"
project stack pending "waiting on upstream #1"
project stack status >"$temp/stack.out"
grep -qx 'Pending: waiting on upstream #1' "$temp/stack.out"
refuse project ship "Ship the thing" 2>"$temp/pending-ship.err"
grep -q "waiting on upstream #1" "$temp/pending-ship.err"
project ship --force "Ship the thing"
rm "$PROJECT_TEST_RUN"
project stack clear
project ship "Ship the thing"
printf 'axi\nrun\n--intent\nShip the thing\n' >"$temp/expected"
cmp "$temp/expected" "$PROJECT_TEST_RUN"
project ship -- "-x marks the spot"
printf 'axi\nrun\n--intent\n-x marks the spot\n' >"$temp/expected"
cmp "$temp/expected" "$PROJECT_TEST_RUN"
rm "$PROJECT_TEST_RUN"
mkdir "$temp/intent"
printf '   \n' >"$temp/intent/blank.txt"
printf 'Ship the thing.\nThe user chose squash merges.\n' >"$temp/intent/intent.txt"
refuse project ship --intent-file
refuse project ship --intent-file "$temp/intent/missing.txt"
refuse project ship --intent-file "$temp/intent/blank.txt"
refuse project ship --intent-file "$temp/intent/intent.txt" extra
test ! -e "$PROJECT_TEST_RUN"
mkdir sub
(cd sub && project ship --intent-file ../../../../intent/intent.txt)
rmdir sub
printf 'axi\nrun\n--intent-file\n%s\n' "$temp/intent/intent.txt" >"$temp/expected"
cmp "$temp/expected" "$PROJECT_TEST_RUN"
rm "$PROJECT_TEST_RUN"
touch unsaved
project ship
rm unsaved
printf 'axi\nrun\n' >"$temp/expected"
cmp "$temp/expected" "$PROJECT_TEST_RUN"
rm "$PROJECT_TEST_RUN"
(cd "$temp/repo" && refuse project ship)
git push -q origin "$PROJECT_TEST_HEAD:refs/heads/feat/test" "$PROJECT_TEST_HEAD:refs/pull/9/head"
feature=$(git rev-parse HEAD)
project ship "Ship the thing"
test "$(git rev-parse HEAD)" = "$PROJECT_TEST_HEAD"
grep -q '^run$' "$PROJECT_TEST_RUN"
grep -q sync "$PROJECT_TEST_SYNC"
rm "$PROJECT_TEST_RUN"
git reset -q --hard "$feature"
touch follow-up
git add follow-up
git commit -qm follow-up
project ship "Ship the thing" 2>"$temp/ship.err"
grep -q "put yours on top" "$temp/ship.err"
test "$(git rev-parse HEAD~1)" = "$PROJECT_TEST_HEAD"
test "$(git log -1 --format=%s)" = follow-up
rm "$PROJECT_TEST_RUN"
git reset -q --hard "$feature"
printf 'local\n' >doc.txt
git add doc.txt
git commit -qm conflicting
conflicting=$(git rev-parse HEAD)
refuse project ship "Ship the thing" 2>"$temp/ship.err"
grep -q "conflict with ones on origin's feat/test" "$temp/ship.err"
test "$(git rev-parse HEAD)" = "$conflicting"
test -z "$(git status --porcelain)"
test ! -e "$PROJECT_TEST_RUN"
git reset -q --hard "$feature"

gh() {
  local payload last entries f now page_num per_page jq_filter prev a
  printf '%s\n' "$*" >>"$PROJECT_TEST_LOG"
  last=${!#}
  page_num=1
  per_page=100
  jq_filter=''
  prev=''
  for a in "$@"; do
    if [ "$prev" = --jq ]; then jq_filter=$a; fi
    prev=$a
  done
  case "$last" in *'&page='*) page_num=${last##*&page=} ;; esac
  case "$last" in *'&per_page='*) per_page=${last##*&per_page=}; per_page=${per_page%%&*} ;; esac
  case "$*" in
    'pr list --repo github.com/owner/demo '*)
      printf '%s\n' '[{"number":9,"isCrossRepository":false,"headRefName":"feat/test","headRefOid":"remote","isDraft":true,"statusCheckRollup":[{"conclusion":"SUCCESS"},{"status":"IN_PROGRESS"},{"state":"FAILURE"}]}]'
      ;;
    *'--method PUT repos/owner/demo/pulls/9/merge'*)
      [[ "$*" == *"merge_method=squash -f sha=$PROJECT_TEST_HEAD" ]] || return 1
      payload=$(git --git-dir="$PROJECT_TEST_ORIGIN" commit-tree "$PROJECT_TEST_HEAD^{tree}" -p trunk -m squash)
      git --git-dir="$PROJECT_TEST_ORIGIN" update-ref refs/heads/trunk "$payload"
      printf '{"merged":true}\n'
      ;;
    *'repos/owner/demo/pulls?state=open&head=owner:feat/layer-a'*)
      if [ -z "$jq_filter" ]; then jq_filter='.'; fi
      jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '."10" + {number: 10, merged: $merged}' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c '{state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number}' | jq -c '[.]' | jq -r "$jq_filter"
      ;;
    *'repos/owner/demo/pulls?state=open&head=owner:feat/layer-b'*)
      if [ "${PROJECT_TEST_STACK_PR_FAIL_LAYER-}" = feat/layer-b ]; then return 1; fi
      if [ -z "$jq_filter" ]; then jq_filter='.'; fi
      jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '."11" + {number: 11, merged: $merged}' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c '{state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number}' | jq -c '[.]' | jq -r "$jq_filter"
      ;;
    *'repos/owner/demo/pulls?state=open&head=owner:feat/layer-c'*)
      if [ -z "$jq_filter" ]; then jq_filter='.'; fi
      jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '."12" + {number: 12, merged: $merged}' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c '{state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number}' | jq -c '[.]' | jq -r "$jq_filter"
      ;;
    *'repos/owner/demo/pulls?state=open&base=feat%2Flayer-a'* | *'repos/owner/demo/pulls?state=open&base=feat/layer-a'*)
      if [ -n "${PROJECT_TEST_CHILD_QUERY_FAILS-}" ]; then return 1; fi
      if [ -z "$jq_filter" ]; then jq_filter='.'; fi
      if [ -n "${PROJECT_TEST_STACK_SIBLING-}" ]; then
        jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '[(."11" + {number: 11, merged: $merged}), (."12" + {number: 12, merged: $merged} | .base = "feat/layer-a")]' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c 'map({state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number})' | jq -r "$jq_filter"
      else
        jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '."11" + {number: 11, merged: $merged}' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c '{state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number}' | jq -c '[.]' | jq -r "$jq_filter"
      fi
      ;;
    *'repos/owner/demo/pulls?state=open&base='*)
      if [ -n "${PROJECT_TEST_CHILD_QUERY_FAILS-}" ]; then return 1; fi
      if [ -z "$jq_filter" ]; then jq_filter='.'; fi
      if [ -f "$PROJECT_TEST_TEMP/stack-child" ]; then
        jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '."12" + {number: 12, merged: $merged}' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c '{state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number}' | jq -c '[.]' | jq -r "$jq_filter"
      else
        printf '[]\n' | jq -r "$jq_filter"
      fi
      ;;
    *'repos/owner/demo/pulls/10')
      jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '."10" + {number: 10, merged: $merged}' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c '{state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number}'
      ;;
    *'repos/owner/demo/pulls/11')
      jq -c --argjson merged "$([ -f "$PROJECT_TEST_TEMP/stack-merged" ] && printf true || printf false)" '."11" + {number: 11, merged: $merged}' "$PROJECT_TEST_TEMP/stack-prs.json" | jq -c '{state: "open", draft: false, merged, base: {ref: .base, repo: {default_branch: "trunk"}}, head: {sha: .sha, ref: .ref, repo: {full_name: "owner/demo"}}, number}'
      ;;
    *'repos/owner/demo/pulls?state=open&head=owner:feat/test'*) printf '9\n' ;;
    *'repos/owner/demo/pulls?state=all&'*"base=trunk"*)
      if [ -f "$PROJECT_TEST_PULLS" ]; then
        jq -c --argjson p "$page_num" --argjson n "$per_page" '.[($p - 1) * $n : $p * $n]' "$PROJECT_TEST_PULLS"
      else
        jq -n --arg sha "$PROJECT_TEST_HEAD" '[{number: 9, base: {ref: "trunk"}, head: {sha: $sha}}]'
      fi
      ;;
    *'repos/owner/demo/commits/'*'/check-runs?'*)
      local sha=${last#repos/owner/demo/commits/}
      sha=${sha%%/*}
      if [ -f "$PROJECT_TEST_TEMP/checks-$sha.json" ]; then
        jq -c --argjson p "$page_num" --argjson n "$per_page" '{check_runs: ((.check_runs // [])[($p - 1) * $n : $p * $n])}' "$PROJECT_TEST_TEMP/checks-$sha.json"
      elif [ -f "$PROJECT_TEST_CHECKS" ]; then
        jq -c --argjson p "$page_num" --argjson n "$per_page" '{check_runs: ((.check_runs // [])[($p - 1) * $n : $p * $n])}' "$PROJECT_TEST_CHECKS"
      else
        now=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
        printf '{"check_runs":[{"name":"Playbook PR gate / No Mistakes","status":"completed","conclusion":"success","app":{"id":15368},"completed_at":"%s"},{"name":"Playbook CI / Verify","status":"completed","conclusion":"success","app":{"id":15368},"completed_at":"%s"}]}\n' "$now" "$now"
      fi
      ;;
    *'repos/owner/demo/pulls/9')
      jq -n --arg sha "$PROJECT_TEST_HEAD" '{
        state: "open", draft: false, base: {ref: "trunk", repo: {default_branch: "trunk"}},
        head: {sha: $sha, ref: "feat/test", repo: {full_name: "owner/demo"}}
      }'
      ;;
    *'--method POST repos/owner/demo/rulesets --input -')
      test ! -e "$PROJECT_TEST_RULE" || return 1
      payload=$(cat)
      jq -e '.bypass_actors == [] and .target == "branch" and .enforcement == "active"
        and (.conditions.ref_name.include | contains(["~DEFAULT_BRANCH"]))
        and .conditions.ref_name.exclude == []
        and any(.rules[]; .type == "deletion")
        and any(.rules[]; .type == "non_fast_forward")
        and any(.rules[]; .type == "pull_request" and .parameters.allowed_merge_methods == ["squash"]
          and .parameters.required_review_thread_resolution == true)
        and any(.rules[]; .type == "required_status_checks"
          and .parameters.strict_required_status_checks_policy == true
          and .parameters.required_status_checks == [
            {context: "Playbook PR gate / No Mistakes", integration_id: 15368},
            {context: "Playbook CI / Verify", integration_id: 15368}
          ])' <<<"$payload" >/dev/null || return 1
      printf '%s\n' "$payload" >"$PROJECT_TEST_RULE"
      ;;
    *'--method PUT repos/owner/demo/rulesets/1 --input -')
      payload=$(cat)
      jq -e '.bypass_actors == [] and .target == "branch" and .enforcement == "active"
        and any(.rules[]; .type == "pull_request" and .parameters.allowed_merge_methods == ["squash"])
        and any(.rules[]; .type == "required_status_checks"
          and .parameters.strict_required_status_checks_policy == true)' <<<"$payload" >/dev/null || return 1
      printf '%s\n' "$payload" >"$PROJECT_TEST_RULE"
      ;;
    *'--method PATCH repos/owner/demo -F delete_branch_on_merge=true')
      jq '.delete_branch_on_merge = true' "$PROJECT_TEST_SETTINGS" >"$PROJECT_TEST_TEMP/settings.tmp"
      mv "$PROJECT_TEST_TEMP/settings.tmp" "$PROJECT_TEST_SETTINGS"
      ;;
    *'--method PUT repos/owner/demo/actions/permissions/workflow'*)
      [[ "$*" == *"default_workflow_permissions=read"* && "$*" == *"can_approve_pull_request_reviews=false"* ]] || return 1
      printf '{"default_workflow_permissions":"read","can_approve_pull_request_reviews":false}\n' >"$PROJECT_TEST_WORKFLOW_PERMS"
      ;;
    *'--method PUT repos/owner/demo/actions/permissions --input -')
      payload=$(cat)
      jq -e --slurpfile cur "$PROJECT_TEST_ACTIONS" '
        .enabled == true and
        (if ($cur[0] | has("allowed_actions")) then
           (($cur[0].allowed_actions) as $a | ((.allowed_actions // $a) == $a))
         else true end) and
        (if ($cur[0].sha_pinning_required == true) then .sha_pinning_required != false else true end)
      ' <<<"$payload" >/dev/null || return 1
      jq --argjson payload "$payload" '. * $payload' "$PROJECT_TEST_ACTIONS" >"$PROJECT_TEST_TEMP/actions.tmp"
      mv "$PROJECT_TEST_TEMP/actions.tmp" "$PROJECT_TEST_ACTIONS"
      ;;
    *'repos/owner/demo/actions/permissions/workflow'*)
      if [ -n "${PROJECT_TEST_WORKFLOW_PERMS_ERROR-}" ]; then
        printf 'HTTP/2.0 %s Error\r\n\r\n{"message":"error"}\n' "$PROJECT_TEST_WORKFLOW_PERMS_ERROR"
        return 1
      fi
      cat "$PROJECT_TEST_WORKFLOW_PERMS"
      ;;
    *'repos/owner/demo/actions/permissions'*)
      if [ -n "${PROJECT_TEST_ACTIONS_ERROR-}" ]; then
        printf 'HTTP/2.0 %s Error\r\n\r\n{"message":"error"}\n' "$PROJECT_TEST_ACTIONS_ERROR"
        return 1
      fi
      cat "$PROJECT_TEST_ACTIONS"
      ;;
    *'repos/owner/demo/rulesets?includes_parents=true'*)
      if [ -n "${PROJECT_TEST_RULESETS_ERROR-}" ]; then
        printf 'HTTP/2.0 %s Error\r\n\r\n{"message":"error"}\n' "$PROJECT_TEST_RULESETS_ERROR"
        return 1
      fi
      if [ -f "$PROJECT_TEST_RULESETS" ]; then
        cat "$PROJECT_TEST_RULESETS"
      elif [ -f "$PROJECT_TEST_RULE" ]; then
        printf '[[{"id":1,"name":"Playbook PR protection","source_type":"Repository"}]]\n'
      else
        printf '[[]]\n'
      fi
      ;;
    *'repos/owner/demo/rulesets/7'*)
      if [ -n "${PROJECT_TEST_RULESET7_ERROR-}" ]; then
        printf 'HTTP/2.0 %s Error\r\n\r\n{"message":"error"}\n' "$PROJECT_TEST_RULESET7_ERROR"
        return 1
      fi
      printf '{"id":7,"name":"Org protection","source_type":"Organization","target":"branch","enforcement":"%s","bypass_actors":%s}\n' "${PROJECT_TEST_RULESET7_ENFORCEMENT:-active}" "${PROJECT_TEST_RULESET7_BYPASS_ACTORS:-[]}"
      ;;
    *'repos/owner/demo/rulesets/1'*)
      if [ -n "${PROJECT_TEST_RULE_ERROR-}" ]; then
        printf 'HTTP/2.0 %s Error\r\n\r\n{"message":"error"}\n' "$PROJECT_TEST_RULE_ERROR"
        return 1
      fi
      cat "$PROJECT_TEST_RULE"
      ;;
    *'repos/owner/demo/rules/branches/trunk'*)
      if [ -n "${PROJECT_TEST_RULES_ERROR-}" ]; then
        printf 'HTTP/2.0 %s Error\r\n\r\n{"message":"error"}\n' "$PROJECT_TEST_RULES_ERROR"
        return 1
      fi
      if [ -f "$PROJECT_TEST_EFFECTIVE_RULES" ]; then
        cat "$PROJECT_TEST_EFFECTIVE_RULES"
      elif [ -f "$PROJECT_TEST_RULE" ] && jq -e '.enforcement == "active"' "$PROJECT_TEST_RULE" >/dev/null; then
        jq -c '[ [(.rules // [])[] | . + {ruleset_id: 1, ruleset_source_type: "Repository", ruleset_source: "owner/demo"}] ]' "$PROJECT_TEST_RULE"
      else
        printf '[[]]\n'
      fi
      ;;
    *'repos/owner/demo/branches/trunk/protection'*)
      if [ -n "${PROJECT_TEST_CLASSIC_ERROR-}" ]; then
        printf 'HTTP/2.0 %s Error\r\n\r\n{"message":"error"}\n' "$PROJECT_TEST_CLASSIC_ERROR"
        return 1
      fi
      if [ -f "$PROJECT_TEST_CLASSIC" ]; then
        cat "$PROJECT_TEST_CLASSIC"
      else
        printf 'HTTP/2.0 404 Not Found\r\n\r\n{"message":"Branch not protected"}\n'
        return 1
      fi
      ;;
    *'repos/owner/demo/contents/checks/protection.yml?ref=trunk')
      if [ ! -f "$PROJECT_TEST_TEMP/protection.yml" ]; then
        printf 'HTTP/2.0 404 Not Found\r\n\r\n{"message":"Not Found"}\n'
        return 1
      fi
      jq -n --arg content "$(base64 <"$PROJECT_TEST_TEMP/protection.yml")" '{encoding: "base64", content: $content}'
      ;;
    *'repos/owner/demo/rulesets')
      if [ -n "${PROJECT_TEST_PLAN_ERROR-}" ]; then
        printf 'HTTP/2.0 403 Forbidden\r\n\r\n{"message":"%s"}\n' "$PROJECT_TEST_PLAN_ERROR"
        return 1
      fi
      printf '[]\n'
      ;;
    *'repos/owner/demo/contents/.github/workflows'*)
      if [ "$last" = 'repos/owner/demo/contents/.github/workflows' ]; then
        if [ ! -d "$PROJECT_TEST_REMOTE_WORKFLOWS" ]; then
          printf 'HTTP/2.0 404 Not Found\r\n\r\n{"message":"Not Found"}\n'
          return 1
        fi
        entries='[]'
        for f in "$PROJECT_TEST_REMOTE_WORKFLOWS"/*.yml "$PROJECT_TEST_REMOTE_WORKFLOWS"/*.yaml; do
          [ -f "$f" ] || continue
          entries=$(jq -c --arg name "$(basename "$f")" --arg path ".github/workflows/$(basename "$f")" \
            '. + [{name: $name, path: $path, type: "file"}]' <<<"$entries")
        done
        printf '%s\n' "$entries"
      else
        f="$PROJECT_TEST_REMOTE_WORKFLOWS/${last##*/}"
        [ -f "$f" ] || return 1
        jq -n --arg content "$(base64 <"$f" | tr -d '\n')" '{encoding: "base64", content: $content}'
      fi
      ;;
    *'repos/owner/demo') cat "$PROJECT_TEST_SETTINGS" ;;
    *) return 99 ;;
  esac
}
export -f gh

nix() {
  printf '%s %s\n' "$PWD" "$1 ${!#}" >>"$PROJECT_TEST_NIX"
  case "$1" in
    eval)
      [ "$PROJECT_TEST_AFTER_MERGE" != broken ] || return 1
      if [ "$PROJECT_TEST_AFTER_MERGE" = absent ]; then echo false; else echo true; fi
      ;;
    run) [ "$PROJECT_TEST_AFTER_MERGE" = passes ] ;;
    *) return 99 ;;
  esac
}
export -f nix
export PROJECT_TEST_AFTER_MERGE=passes

project protect | jq -e '.enforcement == "active"
  and .bypass_actors == []
  and any(.rules[]; .type == "pull_request" and .parameters.allowed_merge_methods == ["squash"]
    and .parameters.required_review_thread_resolution == true
    and .parameters.required_approving_review_count == 0)
  and any(.rules[]; .type == "required_status_checks"
    and .parameters.strict_required_status_checks_policy == true
    and .parameters.required_status_checks == [
      {context: "Playbook PR gate / No Mistakes", integration_id: 15368},
      {context: "Playbook CI / Verify", integration_id: 15368}
    ])' >/dev/null
project protect --team | jq -e '.rules[] | select(.type == "pull_request").parameters
  | .required_approving_review_count == 1
    and .dismiss_stale_reviews_on_push == true
    and .require_last_push_approval == true' >/dev/null
: >"$PROJECT_TEST_LOG"
project protect | jq -e '.enforcement == "active"' >/dev/null
test ! -s "$PROJECT_TEST_LOG"
refuse project protect --repo owner/demo
refuse project protect --apply --repo owner/demo
refuse project protect --status --repo bad
refuse project protect --bogus

refuse project protect --status >"$temp/status.out" 2>"$temp/status.err"
grep -q 'Actions: enabled=true allowed_actions=all sha_pinning_required=false' "$temp/status.out"
grep -q 'workflows_sha_pinned=true workflow_files=1' "$temp/status.out"
refuse grep -q -- '--method' "$PROJECT_TEST_LOG"

printf '{"check_runs":[{"name":"Playbook PR gate / No Mistakes","status":"completed","conclusion":"success","app":{"id":15368},"completed_at":"%s"},{"name":"Playbook CI / Verify","status":"completed","conclusion":"failure","app":{"id":15368},"completed_at":"%s"}]}\n' \
  "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" >"$PROJECT_TEST_CHECKS"
refuse project protect --apply >"$temp/apply.out" 2>"$temp/apply.err"
grep -q 'within 7 days' "$temp/apply.err"
test ! -e "$PROJECT_TEST_RULE"
refuse grep -q -- '--method' "$PROJECT_TEST_LOG"
rm "$PROJECT_TEST_CHECKS"

stale=$(date -u -d '8 days ago' '+%Y-%m-%dT%H:%M:%SZ')
printf '{"check_runs":[{"name":"Playbook PR gate / No Mistakes","status":"completed","conclusion":"success","app":{"id":15368},"completed_at":"%s"},{"name":"Playbook CI / Verify","status":"completed","conclusion":"success","app":{"id":15368},"completed_at":"%s"}]}\n' \
  "$stale" "$stale" >"$PROJECT_TEST_CHECKS"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'within 7 days' "$temp/apply.err"
test ! -e "$PROJECT_TEST_RULE"
rm "$PROJECT_TEST_CHECKS"

now=$(date -u '+%Y-%m-%dT%H:%M:%SZ')
printf '{"check_runs":[{"name":"Playbook PR gate / No Mistakes","status":"completed","conclusion":"success","app":{"id":999},"completed_at":"%s"},{"name":"Playbook CI / Verify","status":"completed","conclusion":"success","app":{"id":15368},"completed_at":"%s"}]}\n' \
  "$now" "$now" >"$PROJECT_TEST_CHECKS"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'within 7 days' "$temp/apply.err"
rm "$PROJECT_TEST_CHECKS"
jq -n --arg sha "$PROJECT_TEST_HEAD" '[{number: 9, base: {ref: "other"}, head: {sha: $sha}}]' >"$PROJECT_TEST_PULLS"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'within 7 days' "$temp/apply.err"
rm "$PROJECT_TEST_PULLS"

jq -cn --arg now "$now" '{check_runs: ([range(100) | {name: "filler", status: "completed", conclusion: "success", app: {id: 15368}, completed_at: $now}] + [{name: "Playbook PR gate / No Mistakes", status: "completed", conclusion: "success", app: {id: 15368}, completed_at: $now}, {name: "Playbook CI / Verify", status: "completed", conclusion: "success", app: {id: 15368}, completed_at: $now}])}' >"$PROJECT_TEST_TEMP/checks-goodsha.json"
printf '{"check_runs":[]}\n' >"$PROJECT_TEST_CHECKS"
jq -cn '[range(100) | {number: ., base: {ref: "trunk"}, head: {sha: ("dummy" + tostring)}}] + [{number: 101, base: {ref: "trunk"}, head: {sha: "goodsha"}}]' >"$PROJECT_TEST_PULLS"
project protect --apply
rm "$PROJECT_TEST_PULLS" "$PROJECT_TEST_CHECKS" "$PROJECT_TEST_TEMP/checks-goodsha.json"

project protect --apply
project protect --status >"$temp/status.out"
grep -q 'Protection audit for owner/demo (branch trunk, solo):' "$temp/status.out"
grep -q 'Effective:.*strict_checks=true.*approvals=0' "$temp/status.out"
grep -q 'Actions: enabled=true allowed_actions=all sha_pinning_required=true sha_pinning_supported=true workflows_sha_pinned=true workflow_files=1' "$temp/status.out"
grep -q 'Workflow permissions: default_workflow_permissions=read can_approve_pull_request_reviews=false' "$temp/status.out"
grep -q 'delete_branch_on_merge=true' "$temp/status.out"
jq -e '.rules[] | select(.type == "pull_request").parameters
  | .required_approving_review_count == 0
    and .dismiss_stale_reviews_on_push == false
    and .require_last_push_approval == false' "$PROJECT_TEST_RULE" >/dev/null
jq -e '.rules[] | select(.type == "required_status_checks").parameters
  | .strict_required_status_checks_policy == true and (.required_status_checks | length) == 2' "$PROJECT_TEST_RULE" >/dev/null
: >"$PROJECT_TEST_LOG"
project protect --apply
refuse grep -qE -- '--method (POST|PUT|PATCH)' "$PROJECT_TEST_LOG"
project protect --apply --team
project protect --status --team >"$temp/status.out"
grep -q 'Protection audit for owner/demo (branch trunk, team):' "$temp/status.out"
grep -q 'approvals=1 dismiss_stale=true last_push_approval=true' "$temp/status.out"
project protect --status >"$temp/status.out"
grep -q 'Protection audit for owner/demo (branch trunk, team):' "$temp/status.out"
: >"$PROJECT_TEST_LOG"
project protect --apply
refuse grep -qE -- '--method (POST|PUT|PATCH)' "$PROJECT_TEST_LOG"

jq '
  .rules |= map(select(.type != "deletion"))
  | .rules |= map(if .type == "pull_request" then
      .parameters.required_approving_review_count = 2
      | .parameters.require_code_owner_review = true
    else . end)
  | .rules |= map(if .type == "required_status_checks" then
      .parameters.required_status_checks |= map(select(.context == "Playbook PR gate / No Mistakes"))
      | .parameters.required_status_checks += [{context: "Other / Check", integration_id: 42}]
    else . end)
  | .rules += [{type: "required_linear_history"}]
' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
refuse project protect --status 2>"$temp/status.err"
jq '.conditions.ref_name.include = ["~DEFAULT_BRANCH", "refs/heads/release"]' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'Review the existing ruleset scope' "$temp/apply.err"
jq '.conditions.ref_name = {include: ["~DEFAULT_BRANCH"], exclude: []}' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
project protect --apply
jq -e '.rules | any(.type == "deletion")' "$PROJECT_TEST_RULE" >/dev/null
jq -e '.rules | any(.type == "required_linear_history")' "$PROJECT_TEST_RULE" >/dev/null
jq -e '.rules[] | select(.type == "pull_request").parameters
  | .required_approving_review_count == 2 and .require_code_owner_review == true' "$PROJECT_TEST_RULE" >/dev/null
jq -e '.rules[] | select(.type == "required_status_checks").parameters.required_status_checks
  | contains([
      {context: "Playbook PR gate / No Mistakes", integration_id: 15368},
      {context: "Playbook CI / Verify", integration_id: 15368},
      {context: "Other / Check", integration_id: 42}
    ])' "$PROJECT_TEST_RULE" >/dev/null
project protect --status >/dev/null
jq '.rules |= map(if .type == "required_status_checks" then .parameters.required_status_checks |= map(if .context == "Playbook CI / Verify" then .integration_id = 999 else . end) else . end)' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
project protect --apply
jq -e '.rules[] | select(.type == "required_status_checks").parameters.required_status_checks
  | map(select(.context == "Playbook CI / Verify")) == [{context: "Playbook CI / Verify", integration_id: 15368}]
    and any(.[]; .context == "Other / Check" and .integration_id == 42)
    and any(.[]; .context == "Playbook PR gate / No Mistakes" and .integration_id == 15368)' "$PROJECT_TEST_RULE" >/dev/null
jq '.conditions.ref_name.include = ["~DEFAULT_BRANCH", "refs/heads/release"]' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'Review the existing ruleset scope' "$temp/apply.err"
jq '.conditions.ref_name = {include: ["~DEFAULT_BRANCH"], exclude: []}' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"

jq '.bypass_actors = [{actor_id: 5, actor_type: "User", bypass_mode: "always"}]' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
refuse project protect --status 2>"$temp/status.err"
grep -q 'no bypass actors' "$temp/status.err"
project protect --apply
jq -e '.bypass_actors == []' "$PROJECT_TEST_RULE" >/dev/null
project protect --status >/dev/null

mv "$PROJECT_TEST_RULE" "$temp/rule.saved"
jq -n '{
  enforce_admins: {enabled: true},
  required_status_checks: {strict: true, contexts: [], checks: [
    {context: "Playbook PR gate / No Mistakes", app_id: 15368},
    {context: "Playbook CI / Verify", app_id: 15368}
  ]},
  required_pull_request_reviews: {
    required_approving_review_count: 0, dismiss_stale_reviews: false,
    require_code_owner_reviews: false, require_last_push_approval: false
  },
  restrictions: null,
  required_conversation_resolution: {enabled: true},
  allow_force_pushes: {enabled: false},
  allow_deletions: {enabled: false}
}' >"$PROJECT_TEST_CLASSIC"
project protect --status >"$temp/status.out"
grep -q 'Managed ruleset: absent' "$temp/status.out"
jq '.enforce_admins.enabled = false' "$PROJECT_TEST_CLASSIC" >"$temp/classic.tmp"
mv "$temp/classic.tmp" "$PROJECT_TEST_CLASSIC"
refuse project protect --status 2>"$temp/status.err"
jq '.enforce_admins.enabled = true | .restrictions = {users: [{login: "alice"}], teams: [], apps: []}' "$PROJECT_TEST_CLASSIC" >"$temp/classic.tmp"
mv "$temp/classic.tmp" "$PROJECT_TEST_CLASSIC"
refuse project protect --status 2>"$temp/status.err"
jq '.restrictions = {users: [], teams: [{slug: "team"}], apps: []}' "$PROJECT_TEST_CLASSIC" >"$temp/classic.tmp"
mv "$temp/classic.tmp" "$PROJECT_TEST_CLASSIC"
refuse project protect --status 2>"$temp/status.err"
jq '.restrictions = {users: [], teams: [], apps: [{slug: "app"}]}' "$PROJECT_TEST_CLASSIC" >"$temp/classic.tmp"
mv "$temp/classic.tmp" "$PROJECT_TEST_CLASSIC"
refuse project protect --status 2>"$temp/status.err"
rm "$PROJECT_TEST_CLASSIC"
mv "$temp/rule.saved" "$PROJECT_TEST_RULE"

mv "$PROJECT_TEST_RULE" "$temp/rule.saved"
printf '[[{"type":"deletion","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"non_fast_forward","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"pull_request","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"allowed_merge_methods":["squash"],"required_approving_review_count":0,"dismiss_stale_reviews_on_push":false,"require_code_owner_review":false,"require_last_push_approval":false,"required_review_thread_resolution":true}},{"type":"required_status_checks","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"Playbook PR gate / No Mistakes","integration_id":15368},{"context":"Playbook CI / Verify","integration_id":15368}]}}]]\n' >"$PROJECT_TEST_EFFECTIVE_RULES"
: >"$PROJECT_TEST_LOG"
project protect --status >/dev/null
grep -q 'repos/owner/demo/rulesets/7' "$PROJECT_TEST_LOG"
rm "$PROJECT_TEST_EFFECTIVE_RULES"
mv "$temp/rule.saved" "$PROJECT_TEST_RULE"

mv "$PROJECT_TEST_RULE" "$temp/rule.saved"
printf '[[{"type":"deletion","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"non_fast_forward","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"pull_request","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"allowed_merge_methods":["squash"],"required_approving_review_count":0,"dismiss_stale_reviews_on_push":false,"require_code_owner_review":false,"require_last_push_approval":false,"required_review_thread_resolution":true}},{"type":"required_status_checks","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"Playbook PR gate / No Mistakes","integration_id":15368},{"context":"Playbook CI / Verify","integration_id":15368}]}}]]\n' >"$PROJECT_TEST_EFFECTIVE_RULES"
export PROJECT_TEST_RULESET7_ENFORCEMENT=evaluate
refuse project protect --status >"$temp/status.out" 2>"$temp/status.err"
grep -q 'Protect the default branch from deletion' "$temp/status.err"
unset PROJECT_TEST_RULESET7_ENFORCEMENT
rm "$PROJECT_TEST_EFFECTIVE_RULES"
mv "$temp/rule.saved" "$PROJECT_TEST_RULE"

export PROJECT_TEST_ACTIONS_ERROR=403
refuse project protect --status >"$temp/status.out" 2>"$temp/status.err"
grep -q 'inaccessible or unsupported' "$temp/status.err"
grep -q 'sha_pinning_required=inaccessible' "$temp/status.out"
: >"$PROJECT_TEST_LOG"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'inaccessible or unsupported' "$temp/apply.err"
refuse grep -q -- '--method' "$PROJECT_TEST_LOG"
unset PROJECT_TEST_ACTIONS_ERROR
export PROJECT_TEST_CLASSIC_ERROR=403
refuse project protect --status 2>"$temp/status.err"
grep -q 'Classic branch protection' "$temp/status.err"
unset PROJECT_TEST_CLASSIC_ERROR

printf '{"default_workflow_permissions":"write","can_approve_pull_request_reviews":true}\n' >"$PROJECT_TEST_WORKFLOW_PERMS"
refuse project protect --status 2>"$temp/status.err"
grep -q 'default GitHub Actions workflow permissions to read' "$temp/status.err"
grep -q 'Disable GitHub Actions approval of pull request reviews' "$temp/status.err"
project protect --apply
grep -q '"default_workflow_permissions":"read"' "$PROJECT_TEST_WORKFLOW_PERMS"
grep -q '"can_approve_pull_request_reviews":false' "$PROJECT_TEST_WORKFLOW_PERMS"

printf 'name: Test\non: [push]\njobs:\n  test:\n    steps: [{uses: actions/checkout@v4}]\n' >"$PROJECT_TEST_REMOTE_WORKFLOWS/test.yml"
refuse project protect --status >"$temp/status.out" 2>"$temp/status.err"
grep -q 'Pin external workflow actions to full commit SHAs' "$temp/status.err"
grep -q 'workflows_sha_pinned=false workflow_files=1' "$temp/status.out"
: >"$PROJECT_TEST_LOG"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'Pin external workflow actions' "$temp/apply.err"
refuse grep -q -- '--method' "$PROJECT_TEST_LOG"
printf 'name: Test\non: [push]\njobs:\n  test:\n    steps: [{uses: docker://alpine:latest}]\n' >"$PROJECT_TEST_REMOTE_WORKFLOWS/test.yml"
refuse project protect --status >"$temp/status.out" 2>"$temp/status.err"
grep -q 'Pin external workflow actions to full commit SHAs' "$temp/status.err"
grep -q 'workflows_sha_pinned=false workflow_files=1' "$temp/status.out"
: >"$PROJECT_TEST_LOG"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'Pin external workflow actions' "$temp/apply.err"
refuse grep -q -- '--method' "$PROJECT_TEST_LOG"
printf 'name: Test\non: [push]\njobs:\n  test:\n    steps: [{uses: docker://alpine@sha256:%064d}]\n' 0 >"$PROJECT_TEST_REMOTE_WORKFLOWS/test.yml"
project protect --status >"$temp/status.out"
grep -q 'workflows_sha_pinned=true workflow_files=1' "$temp/status.out"
printf 'name: Test\non: [push]\njobs:\n  test:\n    steps: [{uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262}]\n' >"$PROJECT_TEST_REMOTE_WORKFLOWS/test.yml"
rm -rf "$PROJECT_TEST_REMOTE_WORKFLOWS"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Install the PR workflows' "$temp/status.err"
: >"$PROJECT_TEST_LOG"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'Install the PR workflows' "$temp/apply.err"
refuse grep -q -- '--method' "$PROJECT_TEST_LOG"
mkdir -p "$PROJECT_TEST_REMOTE_WORKFLOWS"
printf 'name: Test\non: [push]\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps: [{uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262}]\n' >"$PROJECT_TEST_REMOTE_WORKFLOWS/test.yml"

printf '{"enabled":false,"allowed_actions":"local_only","sha_pinning_required":false}\n' >"$PROJECT_TEST_ACTIONS"
refuse project protect --status >"$temp/status.out" 2>"$temp/status.err"
grep -q 'Actions: enabled=false allowed_actions=local_only' "$temp/status.out"
grep -q 'GitHub Actions is disabled' "$temp/status.err"
: >"$PROJECT_TEST_LOG"
refuse project protect --apply 2>"$temp/apply.err"
grep -q 'GitHub Actions is disabled' "$temp/apply.err"
refuse grep -q -- '--method' "$PROJECT_TEST_LOG"
jq -e '.enabled == false' "$PROJECT_TEST_ACTIONS" >/dev/null
printf '{"enabled":true,"allowed_actions":"local_only","sha_pinning_required":false}\n' >"$PROJECT_TEST_ACTIONS"
refuse project protect --status 2>"$temp/status.err"
grep -q 'pinned to full-length commit SHAs' "$temp/status.err"
project protect --apply
jq -e '.enabled == true and .allowed_actions == "local_only" and .sha_pinning_required == true' "$PROJECT_TEST_ACTIONS" >/dev/null
project protect --status >/dev/null
printf '{"enabled":true,"allowed_actions":"local_only"}\n' >"$PROJECT_TEST_ACTIONS"
project protect --status >"$temp/status.out"
grep -q 'sha_pinning_required=unsupported sha_pinning_supported=false' "$temp/status.out"
project protect --apply
jq -e '.enabled == true and .allowed_actions == "local_only" and (has("sha_pinning_required") | not)' "$PROJECT_TEST_ACTIONS" >/dev/null
printf '{"enabled":true,"allowed_actions":"local_only","sha_pinning_required":false}\n' >"$PROJECT_TEST_ACTIONS"
refuse project protect --status 2>/dev/null
project protect --apply
jq -e '.sha_pinning_required == true and .allowed_actions == "local_only"' "$PROJECT_TEST_ACTIONS" >/dev/null

mkdir -p "$worktree/.github/workflows"
printf 'jobs:\n  local:\n    steps: [{uses: actions/checkout@v4}]\n' >"$worktree/.github/workflows/local.yml"
project protect --status --team >/dev/null
: >"$PROJECT_TEST_LOG"
(cd "$temp" && project protect --status --repo owner/demo --team) >"$temp/status.out"
grep -q 'Protection audit for owner/demo (branch trunk, team):' "$temp/status.out"
grep -q 'Actions: enabled=true allowed_actions=local_only sha_pinning_required=true sha_pinning_supported=true workflows_sha_pinned=true workflow_files=1' "$temp/status.out"
refuse grep -qE -- '--method (POST|PUT|PATCH|DELETE)' "$PROJECT_TEST_LOG"
(cd "$temp" && project protect --status --repo owner/demo) >"$temp/status.out"
grep -q 'branch trunk, team' "$temp/status.out"
rm -rf "$worktree/.github"
jq '.rules |= map(if .type == "pull_request" then .parameters.required_approving_review_count = 0 | .parameters.dismiss_stale_reviews_on_push = false | .parameters.require_last_push_approval = false else . end)' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
before_team_ship=$(git rev-parse HEAD)
mkdir -p .github/workflows
printf 'jobs:\n  audit:\n    uses: Cody-W-Tucker/dev-templates/.github/workflows/protection.yml@%064d\n    with:\n      team: true\n' 0 >"$worktree/.github/workflows/protection.yml"
git add .github/workflows/protection.yml
git commit -qm protection
project ship "Ship the thing" 2>"$temp/ship.err"
grep -q 'for team protection' "$temp/ship.err"
grep -q 'WARNING: GitHub protection is unverified' "$temp/ship.err"
rm -f "$PROJECT_TEST_RUN"
git reset -q --hard "$before_team_ship"
rm -rf "$PROJECT_TEST_REMOTE_WORKFLOWS"
(cd "$temp" && refuse project protect --status --repo owner/demo --team 2>"$temp/status.err")
grep -q 'Install the PR workflows' "$temp/status.err"
mkdir -p "$PROJECT_TEST_REMOTE_WORKFLOWS"
printf 'name: Test\non: [push]\njobs:\n  test:\n    runs-on: ubuntu-latest\n    steps: [{uses: actions/checkout@11d5960a326750d5838078e36cf38b85af677262}]\n' >"$PROJECT_TEST_REMOTE_WORKFLOWS/test.yml"

rm -rf "$worktree/.github" "$PROJECT_TEST_CLASSIC" "$PROJECT_TEST_EFFECTIVE_RULES" "$PROJECT_TEST_RULESETS" "$PROJECT_TEST_PULLS" "$PROJECT_TEST_CHECKS"
printf '{"enabled":true,"allowed_actions":"all","sha_pinning_required":true}\n' >"$PROJECT_TEST_ACTIONS"
printf '{"default_workflow_permissions":"read","can_approve_pull_request_reviews":false}\n' >"$PROJECT_TEST_WORKFLOW_PERMS"
jq '.enforcement = "active" | .bypass_actors = []' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
project protect --apply
project protect --status >/dev/null
: >"$PROJECT_TEST_LOG"
refuse project status x
project status --all >"$temp/overview"
grep -Fq $'worker-1\t#9 draft\t1/3 ok, 1 pending, 1 failed/other (remote head)' "$temp/overview"
project status >"$temp/status.out"
grep -qx "Once the person approves this head: project finish 9 $PROJECT_TEST_HEAD" "$temp/status.out"
grep -q "no-mistakes(document): pushed by the pipeline" "$temp/status.out"
project status 9 | cmp - "$temp/status.out"
refuse project finish 9 "$base"
refuse grep -q 'method PUT' "$PROJECT_TEST_LOG"
jq '.enforcement = "disabled"' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
refuse project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out" 2>"$temp/finish.err"
grep -q 'not effective' "$temp/finish.err"
refuse grep -q 'pulls/9/merge' "$PROJECT_TEST_LOG"
jq '.enforcement = "active"' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
project protect --status >/dev/null
jq '.rules |= map(if .type == "pull_request" then .parameters.required_approving_review_count = 0 | .parameters.dismiss_stale_reviews_on_push = false | .parameters.require_last_push_approval = false else . end)' "$PROJECT_TEST_RULE" >"$temp/rule.tmp"
mv "$temp/rule.tmp" "$PROJECT_TEST_RULE"
project protect --status >/dev/null
mkdir -p "$worktree/.github/workflows"
printf 'jobs:\n  audit:\n    uses: Cody-W-Tucker/dev-templates/.github/workflows/protection.yml@%064d\n    with:\n      team: true\n' 0 >"$worktree/.github/workflows/protection.yml"
: >"$PROJECT_TEST_LOG"
refuse project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out" 2>"$temp/finish.err"
grep -q 'for team protection' "$temp/finish.err"
refuse grep -q 'pulls/9/merge' "$PROJECT_TEST_LOG"
rm -rf "$worktree/.github"
mkdir -p "$PROJECT_TEST_REMOTE_WORKFLOWS"
printf 'jobs:\n  audit:\n    uses: Cody-W-Tucker/dev-templates/.github/workflows/protection.yml@%040d\n    with:\n      team: true\n' 0 >"$PROJECT_TEST_REMOTE_WORKFLOWS/protection.yml"
refuse project protect --status >"$temp/status.out" 2>"$temp/status.err"
grep -q 'for team protection' "$temp/status.err"
: >"$PROJECT_TEST_LOG"
refuse project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out" 2>"$temp/finish.err"
grep -q 'for team protection' "$temp/finish.err"
refuse grep -q 'pulls/9/merge' "$PROJECT_TEST_LOG"
rm -f "$PROJECT_TEST_REMOTE_WORKFLOWS/protection.yml"
mkdir -p "$worktree/.github/workflows"
printf 'jobs:\n  audit:\n    uses: Cody-W-Tucker/dev-templates/.github/workflows/protection.yml@%064d\n    with:\n      team: true\n' 0 >"$worktree/.github/workflows/protection.yml"
project protect --status --repo owner/demo >"$temp/status.out"
grep -q 'branch trunk, solo' "$temp/status.out"
rm -rf "$worktree/.github"

cp "$PROJECT_TEST_RULE" "$temp/rule.full"
cp "$PROJECT_TEST_SETTINGS" "$temp/settings.full"
mkdir -p "$worktree/checks"
printf 'exceptions:\n  verify: the flake needs a private input\n' >"$worktree/checks/protection.yml"
project protect | jq -e '.rules[] | select(.type == "required_status_checks").parameters.required_status_checks
  == [{context: "Playbook PR gate / No Mistakes", integration_id: 15368}, {context: "Playbook CI / Verify", integration_id: 15368}]' >/dev/null
jq '.rules |= map(if .type == "required_status_checks" then .parameters.required_status_checks |= map(select(.context != "Playbook CI / Verify")) else . end)' "$temp/rule.full" >"$PROJECT_TEST_RULE"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Require the Playbook CI / Verify check' "$temp/status.err"
cp "$worktree/checks/protection.yml" "$temp/protection.yml"
rm -r "$worktree/checks"
project protect --status >"$temp/status.out"
grep -qx '  Exception: verify: the flake needs a private input' "$temp/status.out"
grep -qx 'Playbook PR protection is effective on owner/demo, with exceptions: verify.' "$temp/status.out"
jq '.rules |= map(if .type == "required_status_checks" then .parameters.required_status_checks = [{context: "Playbook CI / Verify", integration_id: 15368}] else . end)' "$temp/rule.full" >"$PROJECT_TEST_RULE"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Require the Playbook PR gate / No Mistakes check' "$temp/status.err"
for invalid in 'exceptions: {}' 'exceptions: {verify: ""}' 'exceptions: {verify: true}' 'exceptions: {gate: no}' 'exceptions: {verify: ok}
other: 1' '['; do
  printf '%s\n' "$invalid" >"$temp/protection.yml"
  refuse project protect --status 2>"$temp/status.err"
  grep -q 'checks/protection.yml on trunk is unreadable or invalid' "$temp/status.err"
done
printf 'exceptions:\n  verify: the flake needs a private input\n' >"$temp/protection.yml"
jq '.rules |= map(if .type == "required_status_checks" then .parameters.required_status_checks += [{context: "Custom / Keep", integration_id: 15368}] else . end)' "$temp/rule.full" >"$PROJECT_TEST_RULE"
project protect --apply
jq -e '[.rules[] | select(.type == "required_status_checks").parameters.required_status_checks[] | .context] | sort == ["Custom / Keep", "Other / Check", "Playbook PR gate / No Mistakes"]' "$PROJECT_TEST_RULE" >/dev/null
project protect --status >/dev/null
cp "$temp/rule.full" "$PROJECT_TEST_RULE"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Playbook CI / Verify is still required by branch protection' "$temp/status.err"
project protect --apply
project protect --status >/dev/null
jq -n '{
  enforce_admins: {enabled: true},
  required_status_checks: {strict: true, checks: [
    {context: "Playbook PR gate / No Mistakes", app_id: 15368},
    {context: "Playbook CI / Verify", app_id: 15368}
  ]},
  required_pull_request_reviews: {
    required_approving_review_count: 0, dismiss_stale_reviews: false,
    require_code_owner_reviews: false, require_last_push_approval: false
  },
  restrictions: null,
  required_conversation_resolution: {enabled: true},
  allow_force_pushes: {enabled: false},
  allow_deletions: {enabled: false}
}' >"$PROJECT_TEST_CLASSIC"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Playbook CI / Verify is still required by branch protection' "$temp/status.err"
rm "$PROJECT_TEST_CLASSIC"
project protect --status >/dev/null
printf '[[{"type":"deletion","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"non_fast_forward","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"pull_request","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"allowed_merge_methods":["squash"],"required_approving_review_count":0,"dismiss_stale_reviews_on_push":false,"require_code_owner_review":false,"require_last_push_approval":false,"required_review_thread_resolution":true}},{"type":"required_status_checks","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"Playbook PR gate / No Mistakes","integration_id":15368},{"context":"Playbook CI / Verify","integration_id":15368}]}}]]\n' >"$PROJECT_TEST_EFFECTIVE_RULES"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Playbook CI / Verify is still required by branch protection' "$temp/status.err"
rm "$PROJECT_TEST_EFFECTIVE_RULES"
project protect --status >/dev/null
jq -n '{enforce_admins: {enabled: false}, required_status_checks: {strict: true, checks: [{context: "Playbook CI / Verify", app_id: 15368}]}, restrictions: null}' >"$PROJECT_TEST_CLASSIC"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Playbook CI / Verify is still required by branch protection' "$temp/status.err"
rm "$PROJECT_TEST_CLASSIC"
project protect --status >/dev/null
printf '[[{"type":"deletion","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"non_fast_forward","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org"},{"type":"pull_request","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"allowed_merge_methods":["squash"],"required_approving_review_count":0,"dismiss_stale_reviews_on_push":false,"require_code_owner_review":false,"require_last_push_approval":false,"required_review_thread_resolution":true}},{"type":"required_status_checks","ruleset_id":7,"ruleset_source_type":"Organization","ruleset_source":"org","parameters":{"strict_required_status_checks_policy":true,"required_status_checks":[{"context":"Playbook PR gate / No Mistakes","integration_id":15368},{"context":"Playbook CI / Verify","integration_id":15368}]}}]]\n' >"$PROJECT_TEST_EFFECTIVE_RULES"
export PROJECT_TEST_RULESET7_ENFORCEMENT=active PROJECT_TEST_RULESET7_BYPASS_ACTORS='[{"actor_id":5,"actor_type":"User","bypass_mode":"always"}]'
refuse project protect --status 2>"$temp/status.err"
grep -q 'Playbook CI / Verify is still required by branch protection' "$temp/status.err"
unset PROJECT_TEST_RULESET7_BYPASS_ACTORS
export PROJECT_TEST_RULESET7_ERROR=500
refuse project protect --status 2>"$temp/status.err"
grep -q 'Playbook CI / Verify is still required by branch protection' "$temp/status.err"
unset PROJECT_TEST_RULESET7_ENFORCEMENT PROJECT_TEST_RULESET7_ERROR
rm "$PROJECT_TEST_EFFECTIVE_RULES"
project protect --status >/dev/null
printf 'exceptions:\n  rulesets: the plan has none\n' >"$temp/protection.yml"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Remove the rulesets exception' "$temp/status.err"
rm "$PROJECT_TEST_RULE"
export PROJECT_TEST_RULESETS_ERROR=403 PROJECT_TEST_RULES_ERROR=403 PROJECT_TEST_CLASSIC_ERROR=403
export PROJECT_TEST_PLAN_ERROR='Resource not accessible by personal access token'
refuse project protect --status 2>"$temp/status.err"
grep -q 'Repository rulesets are inaccessible or unsupported' "$temp/status.err"
export PROJECT_TEST_PLAN_ERROR='Upgrade to GitHub Pro or make this repository public to enable this feature.'
project protect --status >"$temp/status.out"
grep -qx 'Playbook PR protection is effective on owner/demo, with exceptions: rulesets.' "$temp/status.out"
refuse project protect --status --team 2>"$temp/status.err"
grep -q 'for team protection' "$temp/status.err"
jq '.delete_branch_on_merge = false' "$temp/settings.full" >"$PROJECT_TEST_SETTINGS"
refuse project protect --status 2>"$temp/status.err"
grep -q 'Enable automatic branch deletion' "$temp/status.err"
: >"$PROJECT_TEST_LOG"
project protect --apply
refuse grep -qE -- '--method (POST|PUT) repos/owner/demo/rulesets' "$PROJECT_TEST_LOG"
project protect --status >/dev/null
: >"$PROJECT_TEST_LOG"
refuse project protect --apply --team 2>"$temp/apply.err"
grep -q 'Team protection needs GitHub rulesets' "$temp/apply.err"
refuse grep -qE -- '--method (POST|PUT|PATCH)' "$PROJECT_TEST_LOG"
: >"$PROJECT_TEST_LOG"
run='{"name":"%s","id":%s,"status":"%s","conclusion":%s,"app":{"id":15368}}'
gate='Playbook PR gate / No Mistakes'
verify='Playbook CI / Verify'
for latest in 'completed "failure"' 'in_progress null' absent; do
  if [ "$latest" = absent ]; then
    printf "{\"check_runs\":[$run]}\n" "$gate" 1 completed '"success"'
  else
    printf "{\"check_runs\":[$run,$run,$run]}\n" "$gate" 1 completed '"success"' "$verify" 3 ${latest} "$verify" 2 completed '"success"'
  fi >"$PROJECT_TEST_TEMP/checks-$PROJECT_TEST_HEAD.json"
  refuse project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out" 2>"$temp/finish.err"
  grep -q 'must have passed on' "$temp/finish.err"
done
refuse grep -q 'pulls/9/merge' "$PROJECT_TEST_LOG"
printf "{\"check_runs\":[$run,$run,$run]}\n" "$gate" 1 completed '"success"' "$verify" 2 completed '"failure"' "$verify" 3 completed '"success"' \
  >"$PROJECT_TEST_TEMP/checks-$PROJECT_TEST_HEAD.json"

: >"$PROJECT_TEST_LOG"
project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out" 2>"$temp/finish.err"
grep -q "Git could not fast-forward it" "$temp/finish.err"
rm "$PROJECT_TEST_TEMP/checks-$PROJECT_TEST_HEAD.json" "$temp/protection.yml"
unset PROJECT_TEST_RULESETS_ERROR PROJECT_TEST_RULES_ERROR PROJECT_TEST_CLASSIC_ERROR PROJECT_TEST_PLAN_ERROR
cp "$temp/rule.full" "$PROJECT_TEST_RULE"
cp "$temp/settings.full" "$PROJECT_TEST_SETTINGS"
test ! -e "$PROJECT_TEST_NIX"
test -d "$worktree"
grep -q "^The work for this PR is still in $worktree on feat/test\. Remove both with wt -C .* remove --foreground --no-hooks --yes -D .* once it holds nothing the PR lacks; if it does, ask the person\.$" "$temp/finish.out"
git -C "$temp/repo" fetch -q origin
git -C "$temp/repo" reset -q --hard origin/trunk
cd "$temp/repo"
project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out"
grep -q "^Updated trunk in $temp/repo" "$temp/finish.out"
grep -q "^The work for this PR is still in $worktree on feat/test\." "$temp/finish.out"
eval "$(sed -n 's/.*Remove both with \(wt .*\) once it holds.*/\1/p' "$temp/finish.out")"
test ! -e "$worktree"
refuse git -C "$temp/repo" show-ref --verify --quiet refs/heads/feat/test
project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out"
refuse grep -q "still in" "$temp/finish.out"
test ! -e "$PROJECT_TEST_NIX"
touch "$temp/repo/flake.nix"
for PROJECT_TEST_AFTER_MERGE in passes absent fails broken; do
  : >"$PROJECT_TEST_NIX"
  project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out" 2>"$temp/finish.err"
  case "$PROJECT_TEST_AFTER_MERGE" in
    passes | fails) grep -qxF "$temp/repo run .#after-merge" "$PROJECT_TEST_NIX" ;;
    *) refuse grep -q ' run ' "$PROJECT_TEST_NIX" ;;
  esac
  case "$PROJECT_TEST_AFTER_MERGE" in
    fails | broken) grep -q "after-merge step failed.*Retry with cd .* && nix run \.#after-merge" "$temp/finish.err" ;;
    *) refuse grep -q "after-merge" "$temp/finish.err" ;;
  esac
done
cd "$temp/repo"
rm -f flake.nix
layer_a=$PROJECT_TEST_HEAD
layer_b=$(git commit-tree "$layer_a^{tree}" -p "$layer_a" -m upper)
git branch feat/layer-a "$layer_a"
git branch feat/layer-b "$layer_b"
git config --local branch.feat/layer-b.projectStackParent feat/layer-a
jq -n --arg a "$layer_a" --arg b "$layer_b" '{"10": {sha: $a, ref: "feat/layer-a", base: "trunk"}, "11": {sha: $b, ref: "feat/layer-b", base: "feat/layer-a"}, "12": {sha: $b, ref: "feat/layer-c", base: "feat/layer-b"}}' >"$PROJECT_TEST_TEMP/stack-prs.json"
: >"$PROJECT_TEST_STACK_LOG"
project status 10 >"$temp/status.out"
grep -qx 'The layers above stay open; run project status in the top layer for the command that merges the whole stack.' "$temp/status.out"
refuse grep -q 'project finish' "$temp/status.out"
export PROJECT_TEST_CHILD_QUERY_FAILS=1
refuse project status 10 >"$temp/status.out" 2>"$temp/status.err"
unset PROJECT_TEST_CHILD_QUERY_FAILS
refuse grep -q 'project finish' "$temp/status.out"
project status 11 >"$temp/status.out"
grep -qx "Stack of 2 PRs on trunk, bottom to top." "$temp/status.out"
grep -qx "Once the person approves every layer's head: project finish 10 $layer_a 11 $layer_b" "$temp/status.out"
git config --local --unset-all branch.feat/layer-b.projectStackParent
git branch -D feat/layer-b
project status 10 >"$temp/status.out"
grep -qx 'The layers above stay open; run project status in the top layer for the command that merges the whole stack.' "$temp/status.out"
refuse grep -q 'project finish' "$temp/status.out"
refuse project finish 11 "$layer_b" 10 "$layer_a" >"$temp/finish.out" 2>"$temp/finish.err"
test ! -s "$PROJECT_TEST_STACK_LOG"
refuse project finish 10 "$layer_a" 11 "$base" >"$temp/finish.out" 2>"$temp/finish.err"
test ! -s "$PROJECT_TEST_STACK_LOG"
printf '{"check_runs":[{"name":"%s","id":1,"status":"completed","conclusion":"success","app":{"id":15368}},{"name":"%s","id":2,"status":"completed","conclusion":"failure","app":{"id":15368}}]}\n' "$gate" "$verify" >"$PROJECT_TEST_TEMP/checks-$layer_b.json"
refuse project finish 10 "$layer_a" 11 "$layer_b" >"$temp/finish.out" 2>"$temp/finish.err"
grep -q "must have passed on $layer_b" "$temp/finish.err"
test ! -s "$PROJECT_TEST_STACK_LOG"
rm "$PROJECT_TEST_TEMP/checks-$layer_b.json"
touch "$PROJECT_TEST_TEMP/stack-child"
: >"$PROJECT_TEST_STACK_LOG"
refuse project finish 10 "$layer_a" 11 "$layer_b" >"$temp/finish.out" 2>"$temp/finish.err"
grep -q 'layer above' "$temp/finish.err"
test ! -s "$PROJECT_TEST_STACK_LOG"
refuse project finish 9 "$PROJECT_TEST_HEAD" >"$temp/finish.out" 2>"$temp/finish.err"
grep -q 'layer above' "$temp/finish.err"
rm "$PROJECT_TEST_TEMP/stack-child"
project finish 10 "$layer_a" 11 "$layer_b" >"$temp/finish.out" 2>"$temp/finish.err"
printf 'owner/demo link --base trunk 10 11\nowner/demo merge 11 --yes --squash\n' >"$temp/expected"
cmp "$temp/expected" "$PROJECT_TEST_STACK_LOG"
grep -qx "Merged https://github.com/owner/demo/pull/10" "$temp/finish.out"
grep -qx "Merged https://github.com/owner/demo/pull/11" "$temp/finish.out"
cd "$temp/repo"
test "$(git rev-parse HEAD)" = "$(git --git-dir="$temp/origin.git" rev-parse trunk)"
git branch -f feat/layer-b "$layer_b"
git branch -f feat/layer-c "$layer_b"
git config --local branch.feat/layer-b.projectStackParent feat/layer-a
git config --local branch.feat/layer-c.projectStackParent feat/layer-b
layer_a_worktree="$temp/layer-a-worktree"
git worktree add -q "$layer_a_worktree" feat/layer-a
(cd "$layer_a_worktree" && project stack) >"$temp/stack.out"
grep -qx "  feat/layer-a: #10 ready, on trunk, head $layer_a" "$temp/stack.out"
grep -qx "  feat/layer-b: #11 ready, on feat/layer-a, head $layer_b" "$temp/stack.out"
grep -qx "  feat/layer-c: #12 ready, on feat/layer-b, head $layer_b" "$temp/stack.out"
export PROJECT_TEST_STACK_PR_FAIL_LAYER=feat/layer-b
(cd "$layer_a_worktree" && project stack) >"$temp/stack.out"
unset PROJECT_TEST_STACK_PR_FAIL_LAYER
grep -qx '  feat/layer-b: PR unknown (GitHub query failed)' "$temp/stack.out"
grep -qx "  feat/layer-c: #12 ready, on feat/layer-b, head $layer_b" "$temp/stack.out"
git config --local --unset-all branch.feat/layer-b.projectStackParent
git config --local --unset-all branch.feat/layer-c.projectStackParent
git branch -D feat/layer-b feat/layer-c
touch "$PROJECT_TEST_TEMP/stack-child"
(cd "$layer_a_worktree" && project stack) >"$temp/stack.out"
grep -qx "  feat/layer-a: #10 ready, on trunk, head $layer_a" "$temp/stack.out"
grep -qx "  feat/layer-b: #11 ready, on feat/layer-a, head $layer_b" "$temp/stack.out"
grep -qx "  feat/layer-c: #12 ready, on feat/layer-b, head $layer_b" "$temp/stack.out"
rm "$PROJECT_TEST_TEMP/stack-child"
export PROJECT_TEST_STACK_SIBLING=1
(cd "$layer_a_worktree" && project stack) >"$temp/stack.out"
unset PROJECT_TEST_STACK_SIBLING
grep -qx "  feat/layer-a: #10 ready, on trunk, head $layer_a" "$temp/stack.out"
grep -qx "  feat/layer-b: #11 ready, on feat/layer-a, head $layer_b" "$temp/stack.out"
grep -qx "  feat/layer-c: #12 ready, on feat/layer-b, head $layer_b" "$temp/stack.out"
export PROJECT_TEST_CHILD_QUERY_FAILS=1
(cd "$layer_a_worktree" && project stack) >"$temp/stack.out"
unset PROJECT_TEST_CHILD_QUERY_FAILS
grep -qx "  feat/layer-a: #10 ready, on trunk, head $layer_a" "$temp/stack.out"
grep -qx '  feat/layer-a: PR unknown (GitHub query failed); listing may be incomplete' "$temp/stack.out"
refuse grep -q 'feat/layer-b: #' "$temp/stack.out"
touch "$PROJECT_TEST_TEMP/stack-child"
git branch feat/layer-b "$layer_b"
layer_b_worktree="$temp/layer-b-worktree"
git worktree add -q "$layer_b_worktree" feat/layer-b
(cd "$layer_b_worktree" && project stack) >"$temp/stack.out"
grep -qx "  feat/layer-a: #10 ready, on trunk, head $layer_a" "$temp/stack.out"
grep -qx "  feat/layer-b: #11 ready, on feat/layer-a, head $layer_b" "$temp/stack.out"
grep -qx "  feat/layer-c: #12 ready, on feat/layer-b, head $layer_b" "$temp/stack.out"
rm "$PROJECT_TEST_TEMP/stack-child"
git worktree remove --force "$layer_b_worktree"
git worktree remove --force "$layer_a_worktree"
git branch -D feat/layer-b
