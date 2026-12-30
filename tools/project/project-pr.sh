project_error() {
  printf 'project: %s\n' "$*" >&2
  exit 1
}

project_compare_ref() {
  jq -rn --arg v "$1" '$v | @uri | gsub("%2F"; "/")'
}

project_usage() {
  case "$1" in
    guide) echo "Usage: project guide [route|sprint|stack|ship]" ;;
    start) echo "Usage: project start <branch> [--from <layer-below>] [directory] | project start --sprint <goal> <part> [directory]" ;;
    stack) echo "Usage: project stack [status] | project stack restack [<layer-below>] | project stack pending <note> | project stack clear" ;;
    sprint) echo "Usage: project sprint start <goal> | project sprint ship <goal> | project sprint status <goal>" ;;
    check) echo "Usage: project check -- <command> [args...] | project check --flake <name>" ;;
    ship) echo "Usage: project ship [--force] [--base <layer-below>] [--] '<what the user asked for>' | project ship [--force] [--base <layer-below>] --intent-file <path> | project ship (reattach to the branch's run)" ;;
    status) echo "Usage: project status [PR number] | project status --all [dirs...]" ;;
    finish) echo "Usage: project finish <PR number> <full reviewed head SHA> [<PR number> <full reviewed head SHA>...] (stack layers bottom to top, or a part PR into its sprint branch)" ;;
    remove) echo "Usage: project remove <branch> <full merged head SHA>" ;;
    pr-workflow) echo "Usage: project pr-workflow <full dev-templates commit SHA>" ;;
    audit-workflow) echo "Usage: project audit-workflow <full dev-templates commit SHA> [--team]" ;;
    update-workflow) echo "Usage: project update-workflow <full dev-templates commit SHA>" ;;
    docs-workflow) echo "Usage: project docs-workflow <full dev-templates commit SHA>" ;;
    protect) echo "Usage: project protect [--status|--apply] [--team] [--repo owner/name (status only)] | project protect --passed [--gate] <full head SHA>..." ;;
  esac
}

project_primary() {
  local entry
  IFS= read -r -d '' entry < <(git worktree list --porcelain -z) ||
    project_error "Run this inside a Git working copy."
  printf '%s\n' "${entry#worktree }"
}

project_start() {
  if [ -n "${PROJECT_OWNER-}" ] && [[ ! "$PROJECT_OWNER" =~ ^[a-zA-Z0-9_.@-]{1,64}$ ]]; then
    project_error "PROJECT_OWNER must be a short agent or person label."
  fi
  local from="" from_given=false sprint="" sprint_given=false positional=()
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --from)
        shift
        [ "$#" -gt 0 ] || project_error "$(project_usage start)"
        [ "$from_given" = false ] || project_error "$(project_usage start)"
        from=$1
        from_given=true
        ;;
      --sprint)
        shift
        [ "$#" -gt 0 ] || project_error "$(project_usage start)"
        [ "$sprint_given" = false ] || project_error "$(project_usage start)"
        sprint=$1
        sprint_given=true
        ;;
      -*)
        project_error "$(project_usage start)"
        ;;
      *)
        positional+=("$1")
        ;;
    esac
    shift
  done
  [ "${#positional[@]}" -ge 1 ] && [ "${#positional[@]}" -le 2 ] || project_error "$(project_usage start)"
  local primary
  primary=$(project_primary)
  if [ "$sprint_given" = true ]; then
    [ "$from_given" = false ] || project_error "Use either --from or --sprint, not both."
    local goal=$sprint part=${positional[0]} branch remote
    project_sprint_check_goal "$goal"
    [[ "$part" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] ||
      project_error "Use a lowercase-hyphenated part name, such as api-docs."
    branch="part/$goal/$part"
    git check-ref-format "refs/heads/$branch" || project_error "Use a valid branch name."
    remote=$(git ls-remote origin "refs/heads/sprint/$goal" | awk -v ref="refs/heads/sprint/$goal" '$2 == ref { print $1 }') ||
      project_error "Could not read origin's sprint/$goal."
    [ -n "$remote" ] ||
      project_error "Sprint branch sprint/$goal does not exist on origin. Start it with: project sprint start $goal"
    git fetch -q origin "refs/heads/sprint/$goal:refs/remotes/origin/sprint/$goal" ||
      project_error "Could not fetch origin's sprint/$goal."
    project_start_worktree_record "$primary" "$branch" "origin/sprint/$goal" "${positional[1]-}" projectSprint "$goal"
    return
  fi
  local branch=${positional[0]} base
  if [[ "$branch" == -* ]] || ! git check-ref-format "refs/heads/$branch"; then
    project_error "Use a valid branch name."
  fi
  if [ "$from_given" = true ]; then
    if [[ "$from" == -* ]] || ! git check-ref-format "refs/heads/$from"; then
      project_error "Use a valid base branch name."
    fi
    [ "$from" != "$branch" ] || project_error "Use a layer branch name distinct from $from."
    git show-ref --verify --quiet "refs/heads/$from" ||
      project_error "Local branch $from does not exist."
    project_start_worktree_record "$primary" "$branch" "$from" "${positional[1]-}" \
      projectStackParent "$from" projectStackBase "$(git rev-parse "refs/heads/$from")"
    project_stack_started "$branch"
    return
  fi
  base=$(project_default_branch)
  [ "$base" != "$branch" ] || project_error "Use a feature branch, not origin's default branch."
  git fetch origin "refs/heads/$base:refs/remotes/origin/$base"
  project_start_worktree_record "$primary" "$branch" "origin/$base" "${positional[1]-}" \
    projectStackBase "$(git rev-parse "refs/remotes/origin/$base")"
}

project_start_worktree() {
  local primary=$1 branch=$2 base=$3 directory=${4-} wt_output="" status=0 existed=false fallback path_args=()
  if git show-ref --verify --quiet "refs/heads/$branch"; then
    existed=true
  fi
  [ -z "$directory" ] || path_args=(--path "$directory")
  wt_output=$(wt switch --create --no-cd --no-hooks --yes --base "$base" ${path_args[@]+"${path_args[@]}"} "$branch" 2>&1) || status=$?
  if [ "$status" -eq 0 ]; then
    [ -z "$wt_output" ] || printf '%s\n' "$wt_output"
    return 0
  fi
  if [ -n "$directory" ] || [ "$existed" = true ] || ! git show-ref --verify --quiet "refs/heads/$branch" || [ -n "$(project_worktree_of "$primary" "$branch")" ]; then
    [ -z "$wt_output" ] || printf '%s\n' "$wt_output" >&2
    return "$status"
  fi
  case "$wt_output" in
    *"could not create leading directories"* | *"Permission denied"*) ;;
    *)
      [ -z "$wt_output" ] || printf '%s\n' "$wt_output" >&2
      return "$status"
      ;;
  esac
  fallback="${XDG_DATA_HOME:-$HOME/.local/share}/worktrees/${primary#/}/$branch"
  if ! git branch -D -- "$branch"; then
    return "$status"
  fi
  status=0
  wt switch --create --no-cd --no-hooks --yes --base "$base" --path "$fallback" "$branch" || status=$?
  if [ "$status" -ne 0 ] && git show-ref --verify --quiet "refs/heads/$branch" && [ -z "$(project_worktree_of "$primary" "$branch")" ]; then
    git branch -D -- "$branch" || true
  fi
  return "$status"
}

project_record_owner() {
  local owner=${PROJECT_OWNER-}
  if [ -z "$owner" ]; then
    if [ -n "${OPENCODE_SESSION_ID-}" ]; then
      owner=opencode
    elif [ -n "${CLAUDECODE-}" ]; then
      owner=claude
    elif [ -n "${CODEX_THREAD_ID-}" ]; then
      owner=codex
    else
      return 0
    fi
  fi
  git config --local "branch.$1.projectStarter" "$owner"
}

project_start_undo() {
  local primary=$1 branch=$2 branch_existed=$3 worktree_existed=$4 worktree
  if [ "$worktree_existed" = false ]; then
    worktree=$(project_worktree_of "$primary" "$branch")
    if [ -n "$worktree" ]; then
      if ! wt -C "$primary" remove --foreground --no-hooks --yes --force --no-delete-branch "$branch" >/dev/null 2>&1; then
        git -C "$primary" worktree remove --force "$worktree" >/dev/null 2>&1 || true
      fi
    fi
  fi
  if [ "$branch_existed" = false ] && [ -z "$(project_worktree_of "$primary" "$branch")" ] &&
    git -C "$primary" show-ref --verify --quiet "refs/heads/$branch"; then
    git -C "$primary" branch -D -- "$branch" >/dev/null 2>&1 ||
      git -C "$primary" update-ref -d "refs/heads/$branch" >/dev/null 2>&1 || true
  fi
}

project_start_record() {
  local primary=$1 branch=$2 branch_existed=$3 worktree_existed=$4 key value failed=false
  local remaining="" removals="" worktree="" command
  shift 4
  if ! project_record_owner "$branch"; then
    failed=true
  fi
  while [ "$failed" = false ] && [ "$#" -gt 0 ]; do
    key=$1
    value=$2
    shift 2
    git config --local "branch.$branch.$key" "$value" || failed=true
  done
  if [ "$failed" = true ]; then
    project_start_undo "$primary" "$branch" "$branch_existed" "$worktree_existed"
    if [ "$worktree_existed" = false ]; then
      worktree=$(project_worktree_of "$primary" "$branch")
      if [ -n "$worktree" ]; then
        remaining="the worktree at $worktree"
        printf -v command 'git -C %q worktree remove --force %q' "$primary" "$worktree"
        removals=$command
      fi
    fi
    if [ "$branch_existed" = false ] && git -C "$primary" show-ref --verify --quiet "refs/heads/$branch"; then
      [ -z "$remaining" ] || remaining="$remaining and "
      remaining="${remaining}the branch $branch"
      printf -v command 'git -C %q branch -D -- %q' "$primary" "$branch"
      removals="${removals:+$removals; }$command"
    fi
    if [ -n "$remaining" ]; then
      project_error "Could not record the labels for $branch. Still present from this command: $remaining. Remove with: $removals. Fix the Git config failure and run project start again."
    fi
    if [ "$branch_existed" = false ] && [ "$worktree_existed" = false ]; then
      project_error "Could not record the labels for $branch, so the worktree and branch this command created were removed. Fix the Git config failure and run project start again."
    fi
    project_error "Could not record the labels for $branch, so only state this command created was removed. Fix the Git config failure and run project start again."
  fi
}

project_start_worktree_record() {
  local primary=$1 branch=$2 base=$3 directory=$4 branch_existed=false worktree_existed=false
  shift 4
  if git show-ref --verify --quiet "refs/heads/$branch"; then
    branch_existed=true
  fi
  if [ -n "$(project_worktree_of "$primary" "$branch")" ]; then
    worktree_existed=true
  fi
  project_start_worktree "$primary" "$branch" "$base" "$directory"
  project_start_record "$primary" "$branch" "$branch_existed" "$worktree_existed" "$@"
}

project_protect_team_requested() {
  local root workflow
  root=$(git rev-parse --show-toplevel 2>/dev/null) || return 1
  for workflow in "$root"/.github/workflows/*; do
    [ -f "$workflow" ] || continue
    if grep -q 'dev-templates/\.github/workflows/protection\.yml@' "$workflow" &&
      grep -qE '^[[:space:]]*team:[[:space:]]*true[[:space:]]*$' "$workflow"; then
      return 0
    fi
  done
  return 1
}

project_ship_format() {
  local root has_formatter
  root=$(git rev-parse --show-toplevel)
  [ -f "$root/flake.nix" ] || return 0
  has_formatter=$(PROJECT_FLAKE=$root nix eval --impure --option warn-dirty false --json --expr \
    "((builtins.getFlake (builtins.getEnv \"PROJECT_FLAKE\")).formatter or { }) ? \${builtins.currentSystem}" 2>/dev/null) || return 0
  [ "$has_formatter" = true ] || return 0
  if ! (cd "$root" && nix fmt --option warn-dirty false -- .) >&2; then
    project_error "nix fmt failed, so nothing was submitted."
  fi
  if [ -n "$(git -C "$root" status --porcelain)" ]; then
    git -C "$root" add -A
    git -C "$root" commit -q -m "chore: format with nix fmt" ||
      project_error "Could not commit the nix fmt changes."
    printf 'Formatted with nix fmt and committed the changes.\n' >&2
  fi
}

project_require_gate() {
  command -v no-mistakes >/dev/null || project_error "Install No Mistakes first."
  git remote get-url no-mistakes >/dev/null 2>&1 ||
    project_error "This repository has no No Mistakes gate, so nothing can review the branch. Run no-mistakes init in $(project_primary), then submit it again."
}

project_ship() {
  local intent=() root primary changes branch status force=false parent base_args=() requested_base="" sprint_goal="" output
  if [ "${1-}" = --force ]; then
    force=true
    shift
  fi
  if [ "${1-}" = --base ]; then
    [ "$#" -ge 2 ] && [ -n "$2" ] || project_error "$(project_usage ship)"
    requested_base=$2
    shift 2
  fi
  if [ "$#" -eq 0 ]; then
    [ "$force" = false ] && [ -z "$requested_base" ] || project_error "$(project_usage ship)"
  elif [ "${1-}" = --intent-file ]; then
    [ "$#" -eq 2 ] || project_error "$(project_usage ship)"
    [ -f "$2" ] && [ -r "$2" ] || project_error "No readable intent file at $2."
    grep -q '[^[:space:]]' < "$2" || project_error "The intent file $2 is empty; write what the user asked for in it."
    intent=(--intent-file "$(realpath -- "$2")")
  else
    if [ "${1-}" = -- ]; then
      shift
    elif [[ "${1-}" == -* ]]; then
      project_error "$(project_usage ship)"
    fi
    [ "$#" -eq 1 ] && [[ "$1" =~ [^[:space:]] ]] || project_error "$(project_usage ship)"
    intent=(--intent "$1")
  fi
  root=$(git rev-parse --show-toplevel)
  primary=$(project_primary)
  [ "$root" != "$primary" ] || project_error "Use project start and work in the separate working copy."
  project_worktree_lock
  project_rebase_guard
  branch=$(git symbolic-ref --short --quiet HEAD) || project_error "Use a named feature branch."
  project_require_gate
  cd "$root"
  if [ "${#intent[@]}" -eq 0 ]; then
    printf 'Reattaching to the No Mistakes run for %s\n' "$branch" >&2
  else
    project_ship_pending_guard "$branch" "$force"
    changes=$(git status --porcelain)
    [ -z "$changes" ] || project_error "Commit your work before submitting it."
    if [[ "$branch" == sprint/* ]]; then
      project_error "Ship the sprint with: project sprint ship ${branch#sprint/}"
    fi
    sprint_goal=$(project_sprint_of "$branch")
    project_sprint_refuse_unlabelled_part "$branch"
    if [ -n "$sprint_goal" ] && [ -n "$requested_base" ]; then
      project_error "A sprint part ships to sprint/$sprint_goal; do not pass --base."
    fi
    project_catch_up "$branch"
    if [ -z "$sprint_goal" ]; then
      project_ship_restack "$branch" "$requested_base"
    fi
    project_ship_format
    if [ -n "$sprint_goal" ]; then
      base_args=(--base-branch "sprint/$sprint_goal" --skip lint)
      printf 'Shipping %s as a part of sprint/%s.\n' "$branch" "$sprint_goal" >&2
    else
      parent=$(project_stack_parent_of "$branch")
      if [ -n "$parent" ]; then
        base_args=(--base-branch "$parent")
        printf 'Shipping %s as a stack layer on %s.\n' "$branch" "$parent" >&2
      fi
    fi
    if (project_repo) >/dev/null 2>&1; then
      "$0" protect --status >&2 ||
        printf 'WARNING: GitHub protection is unverified. You can submit a repair PR, but project finish requires protection.\n' >&2
    fi
    if [ "${intent[0]}" = --intent-file ]; then
      printf 'Submitting to No Mistakes with the intent in %s\n' "${intent[1]}" >&2
    else
      printf 'Submitting to No Mistakes with intent: %s\n' "${intent[1]}" >&2
    fi
  fi
  project_worktree_unlock
  status=0
  output=$(mktemp)
  no-mistakes axi run ${base_args[@]+"${base_args[@]}"} ${intent[@]+"${intent[@]}"} | tee "$output" || status=$?
  no-mistakes axi sync >/dev/null 2>&1 || true
  project_ship_report_behind "$branch"
  if grep -qx 'outcome: checks-passed' "$output"; then
    (project_stack_passed "$branch") ||
      printf 'WARNING: could not work out the next step for the stack; run project stack in this worktree.\n' >&2
  fi
  rm -f "$output"
  return "$status"
}

project_ship_report_behind() {
  local branch=$1 pushed
  pushed=$(git ls-remote origin "refs/heads/$branch" 2>/dev/null | cut -f1) || pushed=""
  [ -n "$pushed" ] || return 0
  git merge-base --is-ancestor "$pushed" HEAD 2>/dev/null && return 0
  printf 'The local %s does not have the commits No Mistakes pushed at %s. The next project ship with an intent brings them in.\n' "$branch" "$pushed" >&2
}

project_catch_up() {
  local branch=$1 pushed
  pushed=$(git ls-remote origin "refs/heads/$branch" 2>/dev/null | cut -f1) || return 0
  [ -n "$pushed" ] || return 0
  git merge-base --is-ancestor "$pushed" HEAD 2>/dev/null && return 0
  no-mistakes axi sync >/dev/null 2>&1 || true
  git merge-base --is-ancestor "$pushed" HEAD 2>/dev/null && return 0
  git fetch -q origin "refs/heads/$branch" ||
    project_error "Could not fetch origin's $branch to bring in the commits No Mistakes pushed."
  pushed=$(git rev-parse FETCH_HEAD)
  if git rebase -q "$pushed" >/dev/null 2>&1; then
    printf 'Brought in the commits on origin'\''s %s and put yours on top of them.\n' "$branch" >&2
    return 0
  fi
  git rebase --abort
  project_error "Your commits conflict with ones on origin's $branch, such as No Mistakes' own fixes, so nothing was submitted and your branch is unchanged. Run git rebase $pushed, resolve the conflicts, then ship again."
}

project_repo() {
  local url
  url=$(git remote get-url origin)
  if [[ "$url" =~ ^(https://github\.com/|git@github\.com:|ssh://git@github\.com/)([[:alnum:]_.-]+/[[:alnum:]_.-]+)$ ]]; then
    printf '%s\n' "${BASH_REMATCH[2]%.git}"
  else
    project_error "Use an origin URL pointing to a repository on github.com."
  fi
}

project_finish_check_landed() {
  local pr=$1 sha=$2
  jq -e --arg sha "$sha" '.head.sha == $sha' <<<"$pr" >/dev/null ||
    project_error "PR #$(jq -r '.number' <<<"$pr") merged, but GitHub now shows its head as $(jq -r '.head.sha' <<<"$pr"), not the reviewed $sha. A commit pushed while the merge ran is not in $base, but someone may also have merged a different head, so compare $base with $(jq -r '.head.sha' <<<"$pr") before removing the branch."
}

project_finish_confirm() {
  local i pr merged missing=()
  for i in "${!numbers[@]}"; do
    pr=$(project_gh_pull "$repo" "${numbers[i]}") ||
      project_error "Could not confirm with GitHub whether PR #${numbers[i]} merged. Run the same command again: it continues from whatever landed."
    merged=$(jq -r '.merged' <<<"$pr")
    if [ "$merged" = true ]; then
      project_finish_check_landed "$pr" "${shas[i]}"
    else
      missing+=("#${numbers[i]}")
    fi
  done
  [ "${#missing[@]}" -eq 0 ] ||
    project_error "GitHub shows ${missing[*]} as not merged (see above). Run the same command again to retry; if a stack never merges, check that stacked pull requests are enabled in the settings of $repo."
}

project_finish_merge_stack() {
  local top=$1 sha=$2 answer uuid status tries=0
  answer=$(gh api --hostname github.com --method PUT "repos/$repo/pulls/$top/merge-async" \
    -f merge_method=squash -f "sha=$sha") || return 1
  uuid=$(jq -r '.details.uuid // empty' <<<"$answer") || return 1
  while :; do
    status=$(jq -r '.status // empty' <<<"$answer") || status=""
    case "$status" in
      merged) return 0 ;;
      failed)
        jq -r '"GitHub: " + (.details.message // "the merge failed")' <<<"$answer" >&2
        return 1
        ;;
      enqueued) project_error "GitHub added the stack to the merge queue. Run the same command again once the queue has merged it." ;;
    esac
    [ -n "$uuid" ] || return 1
    tries=$((tries + 1))
    [ "$tries" -le 300 ] || project_error "GitHub is still merging the stack. Run the same command again to see whether it landed."
    sleep 1
    answer=$(gh api --hostname github.com "repos/$repo/pulls/$top/merge-async/$uuid") || answer=""
  done
}

project_finish_land() {
  project_protect --status
  if [ "$part" = true ]; then
    project_protect_head_passed "$repo" "${shas[0]}" "$(jq -cn --arg gate "$PROTECT_GATE" '[$gate]')"
  elif [ "$PROTECT_RULESETS_WAIVED" = true ] || [ "${#numbers[@]}" -gt 1 ]; then
    for i in "${!shas[@]}"; do
      project_protect_head_passed "$repo" "${shas[i]}"
    done
  fi
  if [ -n "${heads[-1]}" ]; then
    top_child=$(gh api --hostname github.com "repos/$repo/pulls?state=open&base=$(jq -rn --arg v "${heads[-1]}" '$v | @uri')&per_page=100" --jq '.[0].number // empty') ||
      project_error "Could not ask GitHub which PRs sit above ${heads[-1]}, so this command merged nothing. Run it again."
    if [ -n "$top_child" ] || [ -n "$(project_stack_children "${heads[-1]}")" ]; then
      project_stack_refuse_finish "${numbers[-1]}" "${heads[-1]}" "$top_child"
    fi
  fi
  if [ "${#numbers[@]}" -eq 1 ]; then
    result=$(gh api --hostname github.com --method PUT "repos/$repo/pulls/${numbers[0]}/merge" -f merge_method=squash -f "sha=${shas[0]}") || result=""
    jq -e '.merged == true' <<<"$result" >/dev/null 2>&1 || project_finish_confirm
  else
    GH_REPO=$repo gh-stack link --base "$base" "${numbers[@]}" >&2 ||
      project_error "Could not link PRs ${numbers[*]} into a stack on GitHub, so nothing was merged."
    project_finish_merge_stack "${numbers[-1]}" "${shas[-1]}" ||
      printf 'GitHub reported a problem merging the stack, so checking what landed.\n' >&2
    project_finish_confirm
  fi
}

project_finish() {
  [ "$#" -ge 2 ] && [ $(($# % 2)) -eq 0 ] || project_error "$(project_usage finish)"
  local numbers=() shas=() heads=() repo pr base expected head head_ref primary result worktree i n top_child part=false sprint_goal="" actual_base landed=0
  while [ "$#" -gt 0 ]; do
    [[ "$1" =~ ^[1-9][0-9]*$ && "$2" =~ ^[0-9a-f]{40}$ ]] || project_error "$(project_usage finish)"
    for n in ${numbers[@]+"${numbers[@]}"}; do
      [ "$n" != "$1" ] || project_error "PR #$1 is listed twice."
    done
    numbers+=("$1")
    shas+=("$2")
    shift 2
  done
  repo=$(project_repo)
  base=""
  for i in "${!numbers[@]}"; do
    pr=$(project_gh_pull "$repo" "${numbers[i]}") ||
      project_error "Could not read PR #${numbers[i]} from GitHub, so this command merged nothing. Run it again."
    if [ "$i" -eq 0 ]; then
      base=$(jq -er '.base.repo.default_branch' <<<"$pr") ||
        project_error "Could not read PR #${numbers[i]} from GitHub, so this command merged nothing. Run it again."
      expected=$base
    fi
    actual_base=$(jq -r '.base.ref // empty' <<<"$pr")
    head=$(jq -er --arg repo "$repo" 'select((.head.repo.full_name | ascii_downcase) == ($repo | ascii_downcase)) | .head.ref' <<<"$pr") ||
      head=""
    head_ref=$(jq -er '.head.ref' <<<"$pr") || head_ref=""
    sprint_goal=""
    if [ -n "$head_ref" ]; then
      sprint_goal=$(project_sprint_of "$head_ref")
      if [ -n "$sprint_goal" ] && [ -z "$head" ]; then
        project_error "PR #${numbers[i]} comes from another repository; a sprint part must come from this repository, so nothing was merged."
      fi
      if [ -n "$sprint_goal" ] && [ "$actual_base" != "sprint/$sprint_goal" ]; then
        project_error "PR #${numbers[i]} is a sprint part and must be aimed at its recorded sprint branch sprint/$sprint_goal, not $actual_base."
      fi
      if [ "${#numbers[@]}" -eq 1 ] && [ -n "$sprint_goal" ]; then
        part=true
        base=$actual_base
        expected=$base
      fi
    fi
    if jq -e --arg base "$expected" --argjson stack "$([ "${#numbers[@]}" -gt 1 ] && echo true || echo false)" \
      '.merged == true and ($stack or .base.ref == $base)' <<<"$pr" >/dev/null; then
      project_finish_check_landed "$pr" "${shas[i]}"
      landed=$((landed + 1))
      heads+=("$head")
      expected=$head
      continue
    fi
    if ! jq -e --arg base "$expected" --arg sha "${shas[i]}" \
      '.state == "open" and (.draft | not) and .base.ref == $base and .head.sha == $sha' <<<"$pr" >/dev/null; then
      [ "$landed" -eq 0 ] || break
      if [ "${#numbers[@]}" -eq 1 ]; then
        if [ "$part" = true ]; then
          project_error "The PR must be open, ready for review, aimed at its recorded sprint branch $base, and still at the reviewed SHA."
        fi
        project_error "The PR must be open, ready for review, aimed at the default branch, and still at the reviewed SHA."
      fi
      project_error "PR #${numbers[i]} must be open, ready for review, aimed at $expected, and still at the reviewed SHA."
    fi
    if [ -z "$head" ] && [ "${#numbers[@]}" -gt 1 ]; then
      project_error "PR #${numbers[i]} comes from another repository; a stack needs every layer in $repo."
    fi
    heads+=("$head")
    expected=$head
  done
  primary=$(project_primary)
  if [ "$landed" -eq "${#numbers[@]}" ]; then
    printf 'GitHub had already merged this at the reviewed head; finishing the remaining steps.\n' >&2
  elif [ "$landed" -gt 0 ]; then
    project_error "GitHub already merged $landed of these ${#numbers[@]} PRs, so this command merged nothing. Restack the rest onto $base with project stack restack $base, then ship them again."
  else
    project_finish_land
  fi
  for n in "${numbers[@]}"; do
    printf 'Merged https://github.com/%s/pull/%s\n' "$repo" "$n"
  done
  if [ "$part" = false ]; then
    if project_update_primary "$primary" "$base"; then
      project_after_merge "$primary"
    elif [ -f "$primary/flake.nix" ]; then
      printf 'Any after-merge package did not run. Once the main checkout has the merge, run cd %q && nix run .#after-merge if the flake has one.\n' "$primary" >&2
    fi
  fi
  for i in "${!heads[@]}"; do
    head=${heads[i]}
    [ -n "$head" ] || continue
    worktree=$(project_worktree_of "$primary" "$head")
    if [ -n "$worktree" ]; then
      if [ "$part" = true ]; then
        printf 'The work for this PR is still in %s on %s. Remove both with project remove %q %s; it refuses when they hold anything the PR lacks.\n' \
          "$worktree" "$head" "$head" "${shas[i]}"
      else
        printf 'The work for this PR is still in %s on %s. Remove both with project remove %q %s; it refuses when they hold anything the PR lacks, and then ask the person.\n' \
          "$worktree" "$head" "$head" "${shas[i]}"
      fi
    fi
  done
}

project_gh_pull() {
  local err status=0 pull
  err=$(mktemp)
  pull=$(gh api --hostname github.com "repos/$1/pulls/$2" 2>"$err") || status=$?
  [ "$status" -eq 0 ] || cat "$err" >&2
  rm -f "$err"
  [ "$status" -eq 0 ] || return "$status"
  jq -e 'type == "object"' <<<"$pull" >/dev/null || return 1
  printf '%s\n' "$pull"
}

project_worktree_of() {
  git -C "$1" worktree list --porcelain |
    awk -v ref="branch refs/heads/$2" '/^worktree /{path=substr($0, 10)} $0 == ref {print path}'
}

project_commits_lacking() {
  project_commits_without_patch "$1" "$3" "$2"
}

project_remove() {
  [ "$#" -eq 2 ] && [[ "$1" != -* && "$2" =~ ^[0-9a-f]{40}$ ]] || project_error "$(project_usage remove)"
  git check-ref-format "refs/heads/$1" || project_error "$(project_usage remove)"
  local branch=$1 sha=$2 primary tip worktree repo merged lacking changes
  primary=$(project_primary)
  repo=$(project_repo)
  merged=$(gh api --hostname github.com "repos/$repo/pulls?state=closed&head=${repo%%/*}:$(jq -rn --arg v "$branch" '$v | @uri')&per_page=100") ||
    project_error "Could not ask GitHub whether $branch merged at $sha, so nothing was removed."
  jq -e --arg sha "$sha" 'any(.[]; .merged_at != null and .head.sha == $sha)' <<<"$merged" >/dev/null ||
    project_error "No merged PR from $branch has the head $sha, so nothing was removed; ask the person before removing it."
  worktree=$(project_worktree_of "$primary" "$branch")
  [ -n "$worktree" ] || project_error "No worktree has $branch checked out."
  [ "$worktree" != "$primary" ] || project_error "$branch is checked out in the primary checkout; switch it to the default branch first."
  project_worktree_lock "$worktree"
  tip=$(git -C "$primary" rev-parse --verify --quiet "refs/heads/$branch^{commit}") ||
    project_error "There is no local branch $branch."
  if [ "$tip" != "$sha" ] && ! git -C "$primary" cat-file -e "$sha^{commit}" 2>/dev/null; then
    git -C "$primary" fetch -q origin "$sha" 2>/dev/null || true
  fi
  lacking=$(project_commits_lacking "$primary" "$tip" "$sha") ||
    project_error "Could not compare $branch at $tip with $sha, so nothing was removed; ask the person before removing it."
  [ -z "$lacking" ] ||
    project_error "$branch has commits with no identical patch in $sha, so it may hold work the PR lacks; ask the person before removing it:"$'\n'"$lacking"
  changes=$(git -C "$worktree" status --porcelain) || project_error "Could not read the state of $worktree, so nothing was removed."
  [ -z "$changes" ] ||
    project_error "$worktree has changes or untracked files the PR lacks; ask the person before removing it."
  wt -C "$primary" remove --foreground --no-hooks --yes --no-delete-branch "$branch" >&2 ||
    project_error "Could not remove $worktree (see above), so $branch was kept."
  git -C "$primary" update-ref -d "refs/heads/$branch" "$tip" ||
    project_error "$branch gained commits while it was being removed, so the branch was kept; its worktree $worktree is gone. Look at them with git log $tip..$branch and ask the person."
  git -C "$primary" config --local --remove-section "branch.$branch" 2>/dev/null || true
  printf 'Removed %s and its worktree %s.\n' "$branch" "$worktree"
}

project_update_primary() {
  local primary=$1 base=$2 current
  current=$(git -C "$primary" symbolic-ref --short --quiet HEAD || true)
  if [ "$current" != "$base" ]; then
    printf 'Left the main checkout at %s on %s; switch it to %s and pull to get the merge.\n' \
      "$primary" "${current:-a detached HEAD}" "$base" >&2
    return 1
  elif git -C "$primary" pull -q --ff-only origin "$base"; then
    printf 'Updated %s in %s to include the merge.\n' "$base" "$primary"
  else
    printf 'Left %s in %s as it was, because Git could not fast-forward it (see above). Resolve that, then run git -C %q pull --ff-only.\n' \
      "$base" "$primary" "$primary" >&2
    return 1
  fi
}

project_after_merge() {
  local primary=$1 exposed
  [ -f "$primary/flake.nix" ] || return 0
  if exposed=$(PROJECT_FLAKE=$primary nix eval --impure --json --expr \
    "((builtins.getFlake (builtins.getEnv \"PROJECT_FLAKE\")).packages.\${builtins.currentSystem} or { }) ? after-merge"); then
    [ "$exposed" = true ] || return 0
    (cd "$primary" && nix run .#after-merge) && return 0
  fi
  printf 'WARNING: the PR is merged, but the after-merge step failed (see above). Retry with cd %q && nix run .#after-merge\n' "$primary" >&2
}

project_status() {
  if [ "${1-}" = --all ]; then
    shift
    local dir failed=0 trees prs owners parents pendings repo attempted
    [ "$#" -gt 0 ] || set -- .
    printf 'REPOSITORY\tBRANCH\tSTACK\tFILES\tINTEGRATION\tSTARTED_BY\tPR\tCHECKS\tPATH\n'
    for dir in "$@"; do
      trees=$(wt -C "$dir" list --format=json) || { failed=1; continue; }
      jq -e 'if type != "object" then false elif .schema != 2 then false else ((if .repo == null then {} else .repo end) | if type == "object" then ((if .forge == null then {} else .forge end) | type == "object") else false end) end' <<<"$trees" >/dev/null || { failed=1; continue; }
      repo=$(jq -r 'if .repo.forge.host == "github.com" then .repo.forge | "\(.owner)/\(.name)" else "" end' <<<"$trees")
      prs=null
      attempted=false
      if [[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
        attempted=true
        prs=$(GH_PROMPT_DISABLED=1 gh pr list --repo "github.com/$repo" --state open --limit 100 \
          --json number,isDraft,isCrossRepository,headRefName,headRefOid,statusCheckRollup,mergeStateStatus) || prs=null
      fi
      owners=$(git -C "$dir" config --local --get-regexp '^branch\..*\.projectstarter$' || true)
      parents=$(git -C "$dir" config --local --get-regexp '^branch\..*\.projectstackparent$' || true)
      pendings=$(git -C "$dir" config --local --get-regexp '^branch\..*\.projectpending$' || true)
      jq -r --arg owners "$owners" --arg parents "$parents" --arg pendings "$pendings" --argjson attempted "$attempted" --slurpfile pulls <(printf '%s\n' "$prs") '
        def progress:
          [.statusCheckRollup[]? | (.conclusion | select(. != "")) // .state // .status] as $checks |
          if ($checks | length) == 0 then "none"
          else ([$checks[] | select(. == "SUCCESS" or . == "SKIPPED" or . == "NEUTRAL")] | length) as $ok |
            ([$checks[] | select(. == "PENDING" or . == "IN_PROGRESS" or . == "QUEUED" or . == "WAITING" or . == "REQUESTED" or . == "EXPECTED")] | length) as $pending |
            "\($ok)/\($checks|length) ok, \($pending) pending, \(($checks|length)-$ok-$pending) failed/other"
          end;
        ($owners | split("\n") | map(capture("^branch\\.(?<key>.+)\\.projectstarter (?<value>[a-zA-Z0-9_.@-]+)$")) | from_entries) as $started |
        ($parents | split("\n") | map(capture("^branch\\.(?<key>.+)\\.projectstackparent (?<value>.+)$")) | from_entries) as $parent_map |
        ($pendings | split("\n") | map(capture("^branch\\.(?<key>.+)\\.projectpending (?<value>.+)$")) | from_entries) as $pending_map |
        ($parent_map | to_entries | sort_by(.value) | group_by(.value) | map({key: .[0].value, value: map(.key)}) | from_entries) as $children_map |
        (((if .repo.forge.owner and .repo.forge.name then "\(.repo.forge.owner)/\(.repo.forge.name)" elif .repo.forge.name then .repo.forge.name else null end) // (.items | map(select(.worktree.main))[0].worktree.path) // "?")) as $repo |
        .items[] | select(.worktree) |
        . as $tree |
        (.branch // "") as $b |
        ([
          (if $parent_map[$b] then "on \($parent_map[$b])" else empty end),
          (if ($children_map[$b] // [] | length) > 0 then "above: \($children_map[$b] | join(","))" else empty end),
          (if $pending_map[$b] then "pending: \($pending_map[$b])" else empty end)
        ] | if length > 0 then join("; ") else "-" end) as $stack_col |
        ([$pulls[0][]? | select(.isCrossRepository == false and .headRefName == $tree.branch)][0]) as $pr |
        [$repo, (.branch // .head.short_sha), $stack_col,
         (if .worktree.prunable then "prunable"
          elif .worktree.changes == null then "unknown"
          elif .worktree.changes.conflicted then "conflicts"
          elif any(.worktree.changes[]; . == true) then "dirty"
          else "clean" end),
         (.display.state // "unknown"), ($started[.branch // ""] // "-"),
         (if $pr then "#\($pr.number) \(if $pr.isDraft then "draft" else $pr.mergeStateStatus end)"
          elif $attempted == false then "-"
          elif $pulls[0] == null or ($pulls[0]|length) == 100 then "unknown" else "-" end),
         (if $pr then ($pr | progress) + (if $pr.headRefOid == .head.sha then "" else " (remote head)" end) else "-" end),
         .worktree.path] | @tsv' <<<"$trees" || failed=1
    done
    return "$failed"
  fi
  [ "$#" -le 1 ] && [[ "${1-}" =~ ^([1-9][0-9]*)?$ ]] || project_error "$(project_usage status)"
  local repo branch number pr sha ref tip missing child_pr part_goal="" print_goal="" sprint_ref=false
  repo=$(project_repo)
  if [ -n "${1-}" ]; then
    number=$1
  else
    branch=$(git symbolic-ref --short --quiet HEAD) || project_error "$(project_usage status)"
    number=$(gh api --hostname github.com "repos/$repo/pulls?state=open&head=${repo%%/*}:$branch" --jq '.[0].number // empty')
    if [ -z "$number" ]; then
      print_goal=$(project_sprint_of "$branch")
      if [ -z "$print_goal" ] && [[ "$branch" == sprint/* ]]; then
        print_goal=${branch#sprint/}
      fi
      if [ -n "$print_goal" ]; then
        project_sprint_print_status "$print_goal"
      fi
      if [[ "$branch" == sprint/* ]]; then
        project_error "No open PR for $branch yet; submit it with project sprint ship ${branch#sprint/}."
      fi
      project_error "No open PR for $branch yet; submit it with project ship."
    fi
  fi
  pr=$(gh api --hostname github.com "repos/$repo/pulls/$number")
  sha=$(jq -er '.head.sha' <<<"$pr")
  ref=$(jq -er '.head.ref' <<<"$pr")
  if [[ "$ref" == sprint/* ]]; then
    sprint_ref=true
  fi
  part_goal=$(project_sprint_of "$ref")
  if [ -n "$part_goal" ]; then
    project_sprint_print_status "$part_goal"
  elif [[ "$ref" == sprint/* ]]; then
    project_sprint_print_status "${ref#sprint/}"
  fi
  printf 'PR:    https://github.com/%s/pull/%s (%s)\n' "$repo" "$number" \
    "$(jq -r 'if .merged then "merged" elif .state != "open" then .state elif .draft then "draft" else "open" end' <<<"$pr")"
  printf 'Head:  %s\n' "$sha"
  project_stack_print_status "$ref"
  if tip=$(git rev-parse --verify --quiet "refs/heads/$ref^{commit}"); then
    if ! git cat-file -e "$sha^{commit}" 2>/dev/null &&
      ! git fetch -q origin "refs/pull/$number/head" 2>/dev/null; then
      printf 'Could not fetch the head to compare it with the local %s.\n' "$ref"
    else
      missing=$(git log --format='  %h %s' "$tip..$sha")
      if [ -n "$missing" ]; then
        printf 'On the PR but not in the local %s; read them before merging. project ship brings them in under any new commits:\n%s\n' "$ref" "$missing"
      fi
      missing=$(git log --format='  %h %s' "$sha..$tip")
      if [ -n "$missing" ]; then
        printf 'In the local %s but not on the PR; ship them before merging:\n%s\n' "$ref" "$missing"
      fi
    fi
  fi
  if [ -n "$part_goal" ]; then
    if ! jq -e --arg repo "$repo" 'select((.head.repo.full_name | ascii_downcase) == ($repo | ascii_downcase))' <<<"$pr" >/dev/null; then
      printf 'Not ready to finish: a sprint part must come from this repository.\n'
    elif jq -e --arg base "sprint/$part_goal" '.base.ref == $base' <<<"$pr" >/dev/null; then
      if jq -e '.state == "open" and (.draft | not)' <<<"$pr" >/dev/null; then
        child_pr=$(gh api --hostname github.com "repos/$repo/pulls?state=open&base=$(jq -rn --arg v "$ref" '$v | @uri')&per_page=100" --jq '.[0].number // empty')
        if [ -n "$child_pr" ] || [ -n "$(project_stack_children "$ref")" ]; then
          printf 'Not ready to finish: PRs targeting %s are still open.\n' "$ref"
        else
          printf 'When the PR gate has passed on this head (no person needed): project finish %s %s\n' "$number" "$sha"
        fi
      else
        printf 'Not ready to finish: the PR must be open and ready for review.\n'
      fi
    else
      printf 'Not ready to finish: the PR must be aimed at its recorded sprint branch sprint/%s.\n' "$part_goal"
    fi
    return
  fi
  child_pr=$(gh api --hostname github.com "repos/$repo/pulls?state=open&base=$(jq -rn --arg v "$ref" '$v | @uri')&per_page=100" --jq '.[0].number // empty')
  if [ "$sprint_ref" = true ]; then
    if [ -n "$child_pr" ] || [ -n "$(project_stack_children "$ref")" ]; then
      printf 'Not ready to finish: part PRs targeting %s are still open.\n' "$ref"
      return
    fi
  elif [ -n "$(project_stack_children "$ref")" ] || [ -n "$child_pr" ]; then
    printf 'The layers above stay open; run project status in the top layer for the command that merges the whole stack.\n'
    return
  fi
  if jq -e '.base.ref == .base.repo.default_branch' <<<"$pr" >/dev/null; then
    if jq -e '.state == "open" and (.draft | not)' <<<"$pr" >/dev/null; then
      printf 'Review: https://github.com/%s/compare/%s...%s\n' "$repo" "$(project_compare_ref "$(jq -r '.base.ref' <<<"$pr")")" "$(project_compare_ref "$ref")"
      printf 'When merging is authorized: project finish %s %s\n' "$number" "$sha"
    else
      printf 'Not ready to finish: the PR must be open, ready for review and aimed at the default branch.\n'
    fi
    return
  fi
  local layers=() layer below seen default reason=""
  default=$(jq -er '.base.repo.default_branch' <<<"$pr")
  jq -e '.state == "open" and (.draft | not)' <<<"$pr" >/dev/null || reason="this PR must be open and ready for review"
  layer=$(jq -er '.base.ref' <<<"$pr")
  seen=" $ref "
  while [ -z "$reason" ] && [ "$layer" != "$default" ]; do
    case "$seen" in
      *" $layer "*)
        reason="the layers below loop back to $layer"
        break
        ;;
    esac
    seen+="$layer "
    below=$(gh api --hostname github.com "repos/$repo/pulls?state=open&head=${repo%%/*}:$layer" --jq '.[0] // empty')
    if [ -z "$below" ]; then
      reason="layer $layer has no open PR; ship it first"
    elif ! jq -e '.draft | not' <<<"$below" >/dev/null; then
      reason="the PR for layer $layer must be ready for review"
    else
      layers=("$(jq -r '.number' <<<"$below")" "$(jq -r '.head.sha' <<<"$below")" ${layers[@]+"${layers[@]}"})
      layer=$(jq -er '.base.ref' <<<"$below")
    fi
  done
  if [ -n "$reason" ]; then
    printf 'Not ready to finish the stack: %s.\n' "$reason"
  else
    printf 'Stack of %s PRs on %s, bottom to top.\n' $((${#layers[@]} / 2 + 1)) "$default"
    printf 'Review the whole stack: https://github.com/%s/compare/%s...%s\n' "$repo" "$(project_compare_ref "$default")" "$(project_compare_ref "$ref")"
    printf 'When merging the whole stack is authorized: project finish %s %s %s\n' "${layers[*]}" "$number" "$sha"
  fi
}

project_workflow() {
  local template
  template=$(cat "$PROJECT_WORKFLOWS/$1")
  printf '%s\n' "${template//__SHA__/$2}"
}

project_pr_workflow() {
  [ "$#" -eq 1 ] && [[ "$1" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage pr-workflow)"
  project_workflow pr-workflow.yml "$1"
}

project_audit_workflow() {
  local team=false
  if [ "$#" -eq 2 ] && [ "$2" = --team ]; then
    team=true
  elif [ "$#" -ne 1 ]; then
    project_error "$(project_usage audit-workflow)"
  fi
  [[ "$1" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage audit-workflow)"
  if [ "$team" = true ]; then
    project_workflow audit-workflow-team.yml "$1"
  else
    project_workflow audit-workflow.yml "$1"
  fi
}

project_update_workflow() {
  [ "$#" -eq 1 ] && [[ "$1" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage update-workflow)"
  project_workflow update-workflow.yml "$1"
}

project_docs_workflow() {
  [ "$#" -eq 1 ] && [[ "$1" =~ ^[0-9a-f]{40}$ ]] ||
    project_error "$(project_usage docs-workflow)"
  project_workflow docs-workflow.yml "$1"
}

project_protect() {
  if [ "${1-}" = --passed ]; then
    shift
    project_protect_passed "$@"
    return
  fi
  local name='Playbook PR protection'
  local mode='' mode_set=false repo='' repo_given=false team_requested=false
  while [ "$#" -gt 0 ]; do
    case "$1" in
      --status | --apply | --plan)
        [ "$mode_set" = false ] || project_error "$(project_usage protect)"
        mode=$1
        mode_set=true
        ;;
      --team)
        team_requested=true
        ;;
      --repo)
        shift
        [ "$#" -gt 0 ] || project_error "$(project_usage protect)"
        repo=$1
        repo_given=true
        [[ "$repo" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]] ||
          project_error "Use --repo owner/name."
        ;;
      *)
        project_error "$(project_usage protect)"
        ;;
    esac
    shift
  done
  if [ "$mode_set" = false ]; then
    mode=--plan
  fi
  if [ -n "$repo" ] && [ "$mode" != --status ]; then
    project_error "--repo is only valid with --status."
  fi
  local exceptions='{}'
  if [ "$mode" = --plan ]; then
    jq -n --arg name "$name" --argjson team "$team_requested" \
      --argjson required "$(project_protect_required "$exceptions")" -f "$PROJECT_PROTECT_DESIRED"
    return
  fi

  if [ -z "$repo" ]; then
    repo=$(project_repo)
  fi
  local settings branch
  if ! project_protect_http_get "repos/$repo"; then
    project_error "Could not read repository settings for $repo (HTTP $PROTECT_HTTP_STATUS)."
  fi
  settings=$PROTECT_HTTP_BODY
  branch=$(jq -er '.default_branch' <<<"$settings") ||
    project_error "Could not read the default branch for $repo."
  exceptions=$(project_protect_remote_exceptions "$repo" "$branch") ||
    project_error "checks/protection.yml on $branch is unreadable or invalid; it must hold only exceptions: verify or rulesets, each with a reason."
  PROTECT_REQUIRED=$(project_protect_required "$exceptions")
  PROTECT_RULESETS_WAIVED=false
  if jq -e 'has("rulesets")' <<<"$exceptions" >/dev/null &&
    ! project_protect_http_get "repos/$repo/rulesets" && [ "$PROTECT_HTTP_STATUS" = 403 ] &&
    jq -e '.message | startswith("Upgrade to GitHub")' <<<"$PROTECT_HTTP_BODY" >/dev/null 2>&1; then
    PROTECT_RULESETS_WAIVED=true
  fi

  local classic=null classic_inaccessible=false
  if project_protect_http_get "repos/$repo/branches/$branch/protection"; then
    classic=$PROTECT_HTTP_BODY
  elif [ "$PROTECT_HTTP_STATUS" = 404 ]; then
    classic=null
  else
    classic=null
    classic_inaccessible=true
  fi

  local rulesets='[]' listed matched count id
  local managed=null managed_state=absent multiple_managed=false
  local rulesets_inaccessible=false
  if listed=$(gh api --hostname github.com --paginate --slurp "repos/$repo/rulesets?includes_parents=true" 2>/dev/null); then
    if ! rulesets=$(jq -c 'if type == "array" and length > 0 and (.[0] | type) == "array" then [.[][]] else . end' <<<"$listed" 2>/dev/null); then
      rulesets='[]'
      rulesets_inaccessible=true
    fi
  else
    rulesets='[]'
    rulesets_inaccessible=true
  fi
  matched=$(jq -c --arg name "$name" '[.[] | select(.name == $name and ((.source_type // "Repository") == "Repository"))]' <<<"$rulesets")
  count=$(jq 'length' <<<"$matched")
  if [ "$count" -gt 1 ]; then
    multiple_managed=true
  elif [ "$count" -eq 1 ]; then
    id=$(jq -r '.[0].id' <<<"$matched")
    if project_protect_http_get "repos/$repo/rulesets/$id"; then
      managed=$PROTECT_HTTP_BODY
      managed_state=present
    else
      managed_state=inaccessible
    fi
  fi

  local rules='[]' rules_raw rules_inaccessible=false
  if rules_raw=$(gh api --hostname github.com --paginate --slurp "repos/$repo/rules/branches/$branch" 2>/dev/null); then
    if ! rules=$(jq -c 'if type == "array" and length > 0 and (.[0] | type) == "array" then [.[][]] else . end' <<<"$rules_raw" 2>/dev/null); then
      rules='[]'
      rules_inaccessible=true
    fi
  else
    rules='[]'
    rules_inaccessible=true
  fi

  local source_id source_detail source_accessible trusted='[]' enforced_ids='[]' verify_unfiltered=false
  if [ "$classic_inaccessible" = true ]; then
    verify_unfiltered=true
  fi
  while IFS= read -r source_id; do
    [[ "$source_id" =~ ^[0-9]+$ ]] || continue
    source_accessible=false
    if [ "$source_id" = "${id-}" ]; then
      source_detail=$managed
      [ "$managed_state" = present ] && source_accessible=true
    elif project_protect_http_get "repos/$repo/rulesets/$source_id"; then
      source_detail=$PROTECT_HTTP_BODY
      source_accessible=true
    else
      source_detail=null
    fi
    if [ "$source_accessible" = true ]; then
      if [ "$(jq -r '.enforcement // ""' <<<"$source_detail")" = active ]; then
        enforced_ids=$(jq -c --argjson id "$source_id" '. + [$id]' <<<"$enforced_ids")
      fi
    else
      verify_unfiltered=true
    fi
    if jq -e '.enforcement == "active" and .target == "branch" and .bypass_actors == []' <<<"$source_detail" >/dev/null 2>&1; then
      trusted=$(jq -c --argjson id "$source_id" '. + [$id]' <<<"$trusted")
    else
      printf 'Ruleset %s is not an active ruleset without bypass actors or is inaccessible; ignoring its guarantees.\n' "$source_id" >&2
    fi
  done < <(jq -r 'map(.ruleset_id) | unique[]' <<<"$rules")
  if jq -e --argjson ids "$enforced_ids" --arg verify "$PROTECT_VERIFY" '
    any(.[]; (.ruleset_id as $id | $ids | index($id) != null) and .type == "required_status_checks" and any(.parameters.required_status_checks[]?; .context == $verify))
  ' <<<"$rules" >/dev/null; then
    verify_unfiltered=true
  fi
  rules=$(jq -c --argjson trusted "$trusted" 'map(select(.ruleset_id as $id | $trusted | index($id) != null))' <<<"$rules")

  local actions=null actions_error=''
  if project_protect_http_get "repos/$repo/actions/permissions"; then
    if jq -e 'type == "object"' <<<"$PROTECT_HTTP_BODY" >/dev/null 2>&1; then
      actions=$PROTECT_HTTP_BODY
    else
      actions_error="GitHub Actions permissions are inaccessible or unsupported on $repo (HTTP $PROTECT_HTTP_STATUS)."
    fi
  else
    actions_error="GitHub Actions permissions are inaccessible or unsupported on $repo (HTTP $PROTECT_HTTP_STATUS)."
  fi

  local workflow_permissions=null workflow_permissions_error=''
  if project_protect_http_get "repos/$repo/actions/permissions/workflow"; then
    if jq -e 'type == "object"' <<<"$PROTECT_HTTP_BODY" >/dev/null 2>&1; then
      workflow_permissions=$PROTECT_HTTP_BODY
    else
      workflow_permissions_error="GitHub Actions workflow permissions are inaccessible or unsupported on $repo (HTTP $PROTECT_HTTP_STATUS)."
    fi
  else
    workflow_permissions_error="GitHub Actions workflow permissions are inaccessible or unsupported on $repo (HTTP $PROTECT_HTTP_STATUS)."
  fi

  local workflows=null workflows_error=''
  if ! workflows=$(project_protect_remote_workflows "$repo"); then
    workflows=null
    workflows_error="Workflow files are inaccessible or unsupported on $repo."
  fi

  local team_effective_requested=$team_requested
  if [ "$team_effective_requested" = false ] && [ "$(jq -r '.team // false' <<<"$workflows")" = true ]; then
    team_effective_requested=true
  fi
  if [ "$team_effective_requested" = false ] && [ "$repo_given" = false ] && project_protect_team_requested; then
    team_effective_requested=true
  fi

  local evaluation
  evaluation=$(jq -n \
    --argjson settings "$settings" \
    --argjson classic "$classic" \
    --argjson rules "$rules" \
    --argjson managed "$managed" \
    --argjson actions "$actions" \
    --argjson workflow_permissions "$workflow_permissions" \
    --argjson workflows "$workflows" \
    --argjson team_requested "$team_effective_requested" \
    --argjson exceptions "$exceptions" \
    --argjson rulesets_waived "$PROTECT_RULESETS_WAIVED" \
    --argjson verify_unfiltered "$verify_unfiltered" \
    --arg branch "$branch" \
    --arg repo "$repo" \
    --arg managed_state "$managed_state" \
    --argjson rulesets_inaccessible "$rulesets_inaccessible" \
    --argjson rules_inaccessible "$rules_inaccessible" \
    --argjson classic_inaccessible "$classic_inaccessible" \
    --argjson multiple_managed "$multiple_managed" \
    --arg actions_error "$actions_error" \
    --arg workflow_permissions_error "$workflow_permissions_error" \
    --arg workflows_error "$workflows_error" \
    -f "$PROJECT_PROTECT_EFFECTIVE")

  if [ "$mode" = --status ]; then
    project_protect_print_audit "$evaluation" "$repo" "$branch"
    if [ "$(jq '.blockers + .issues | length' <<<"$evaluation")" -gt 0 ]; then
      project_protect_print_findings "$evaluation"
      project_error "Playbook PR protection is not effective on $repo."
    fi
    if [ "$exceptions" = '{}' ]; then
      printf 'Playbook PR protection is effective on %s.\n' "$repo"
    else
      printf 'Playbook PR protection is effective on %s, with exceptions: %s.\n' "$repo" "$(jq -r 'keys | join(", ")' <<<"$exceptions")"
    fi
    return
  fi

  if [ "$(jq '.blockers | length' <<<"$evaluation")" -gt 0 ]; then
    jq -r '.blockers[] | "Protection blocker: \(.)"' <<<"$evaluation" >&2
    project_error "Cannot apply Playbook PR protection on $repo while protection settings are inaccessible or unsupported."
  fi
  if [ "$PROTECT_RULESETS_WAIVED" = true ] && [ "$(jq -r '.team' <<<"$evaluation")" = true ]; then
    project_error "Team protection needs GitHub rulesets, which are unavailable on $repo, so protection cannot be applied."
  fi
  if [ "$(jq -r '.summary.allow_squash_merge' <<<"$evaluation")" != true ]; then
    project_error "Enable squash merges in GitHub settings first."
  fi
  project_protect_checks_ready "$repo" "$branch"

  local team_effective desired merged existing_core merged_core
  team_effective=$(jq -r '.team' <<<"$evaluation")
  desired=$(jq -n --arg name "$name" --argjson team "$team_effective" --argjson required "$PROTECT_REQUIRED" -f "$PROJECT_PROTECT_DESIRED")
  if [ "$PROTECT_RULESETS_WAIVED" = true ]; then
    :
  elif [ "$managed_state" = present ]; then
    jq -e '.target == "branch" and (.bypass_actors | type == "array") and
      .conditions.ref_name == {include: ["~DEFAULT_BRANCH"], exclude: []}' <<<"$managed" >/dev/null ||
      project_error "Review the existing ruleset scope and bypass list on GitHub before applying protection."
    merged=$(jq -n --argjson existing "$managed" --argjson desired "$desired" --arg branch "$branch" --argjson drop_contexts "$(jq -c --arg verify "$PROTECT_VERIFY" '[if has("verify") then $verify else empty end]' <<<"$exceptions")" -f "$PROJECT_PROTECT_MERGE")
    existing_core=$(jq -S -c '{name, target, enforcement, bypass_actors, conditions, rules}' <<<"$managed")
    merged_core=$(jq -S -c . <<<"$merged")
    if [ "$existing_core" != "$merged_core" ]; then
      gh api --hostname github.com --method PUT "repos/$repo/rulesets/$id" --input - <<<"$merged" >/dev/null
    fi
  elif [ "$managed_state" = absent ]; then
    gh api --hostname github.com --method POST "repos/$repo/rulesets" --input - <<<"$desired" >/dev/null
  fi

  if [ "$(jq -r '.summary.delete_branch_on_merge' <<<"$evaluation")" != true ]; then
    gh api --hostname github.com --method PATCH "repos/$repo" -F delete_branch_on_merge=true >/dev/null
  fi

  local actions_changed actions_payload
  actions_changed=$(jq -r '
    .summary.actions as $a | .summary.workflows as $w |
    if $a.available != true then false
    elif $a.enabled != true then false
    elif $a.sha_pinning_supported then
      (if ($a.sha_pinning_required == true or $w.require_sha_pinning) then ($a.sha_pinning_required != true) else false end)
    else false end
  ' <<<"$evaluation")
  if [ "$actions_changed" = true ]; then
    actions_payload=$(jq -c '
      .summary.actions as $a | .summary.workflows as $w |
      {enabled: true}
      + (if $a.allowed_actions != null then {allowed_actions: $a.allowed_actions} else {} end)
      + (if $a.sha_pinning_supported then
          {sha_pinning_required: (if $a.sha_pinning_required == true or $w.require_sha_pinning then true else false end)}
         else {} end)
    ' <<<"$evaluation")
    gh api --hostname github.com --method PUT "repos/$repo/actions/permissions" --input - <<<"$actions_payload" >/dev/null
  fi

  local workflow_permissions_changed
  workflow_permissions_changed=$(jq -r '
    .summary.workflow_permissions as $w |
    if $w.available != true then false
    else (($w.default_workflow_permissions != "read") or ($w.can_approve_pull_request_reviews != false)) end
  ' <<<"$evaluation")
  if [ "$workflow_permissions_changed" = true ]; then
    gh api --hostname github.com --method PUT "repos/$repo/actions/permissions/workflow" \
      -F default_workflow_permissions=read -F can_approve_pull_request_reviews=false >/dev/null
  fi
  printf 'Playbook PR protection applied on %s.\n' "$repo"
}
