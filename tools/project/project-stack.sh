project_stack_parent_of() {
  local branch=$1 dir=${2-.}
  git -C "$dir" config --local --get "branch.$branch.projectStackParent" 2>/dev/null || true
}

project_stack_pending_of() {
  local branch=$1 dir=${2-.}
  git -C "$dir" config --local --get "branch.$branch.projectPending" 2>/dev/null || true
}

project_stack_children() {
  local parent=$1 dir=${2-.} line key value child
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    key=${line%% *}
    value=${line#* }
    [ "$value" = "$parent" ] || continue
    child=${key#branch.}
    child=${child%.projectstackparent}
    if git -C "$dir" show-ref --verify --quiet "refs/heads/$child"; then
      printf '%s\n' "$child"
    fi
  done < <(git -C "$dir" config --local --get-regexp '^branch\..*\.projectstackparent$' 2>/dev/null || true)
}

project_stack_below() {
  local branch=$1 parent seen chain=()
  seen=" $branch "
  parent=$(project_stack_parent_of "$branch")
  while [ -n "$parent" ]; do
    case "$seen" in
      *" $parent "*) project_error "The layers below $branch loop back to $parent; give one of them a new place with project stack restack <layer-below>." ;;
    esac
    seen+="$parent "
    chain=("$parent" ${chain[@]+"${chain[@]}"})
    parent=$(project_stack_parent_of "$parent")
  done
  [ "${#chain[@]}" -eq 0 ] || printf '%s\n' "${chain[@]}"
}

project_stack_above() {
  local branch=$1 dir=${2-.}
  local seen=" $branch " current child i=0
  local -a queue=("$branch")
  while [ "$i" -lt "${#queue[@]}" ]; do
    current=${queue[i]}
    i=$((i + 1))
    while IFS= read -r child; do
      [ -n "$child" ] || continue
      case "$seen" in *" $child "*) continue ;; esac
      seen+="$child "
      queue+=("$child")
      printf '%s\n' "$child"
    done < <(project_stack_children "$current" "$dir")
  done
}

project_stack_join() {
  jq -r -R -s 'split("\n") | map(select(length > 0)) | join(", ")'
}

project_stack_say() {
  local key=$1 line name
  shift
  line=$(awk -v key="- \`$key\`: " 'index($0, key) == 1 { print substr($0, length(key) + 1) }' "$PROJECT_GUIDES/references/stack.md")
  [ -n "$line" ] || project_error "The stack guide has no $key message."
  while [ "$#" -gt 0 ]; do
    name=$1
    line=${line//"{$name}"/"$2"}
    shift 2
  done
  printf '%s Read project guide stack for the rest.\n' "$line"
}

project_stack_started() {
  local branch=$1 default below
  default=$(git symbolic-ref --short --quiet refs/remotes/origin/HEAD || true)
  below=$(project_stack_below "$branch")
  project_stack_say start layer "$branch" below "$(project_stack_parent_of "$branch")" \
    stack "$(printf '%s\n' "${default#origin/}" "$below" "$branch" | jq -r -R -s 'split("\n") | map(select(length > 0)) | join(" <- ")')"
}

project_stack_shipped() {
  local layer=$1 remote=$2 local_sha
  [ -n "$remote" ] || return 1
  local_sha=$(git rev-parse --verify --quiet "refs/heads/$layer^{commit}" || true)
  [ -z "$local_sha" ] || ! project_stack_unshipped "$local_sha" "$remote"
}

project_stack_passed() {
  local branch=$1 above tip layer remote stale=() unshipped=() top=""
  above=$(project_stack_above "$branch")
  if [ -z "$above" ]; then
    [ -n "$(project_stack_parent_of "$branch")" ] || return 0
    project_status || return 1
    project_stack_say top-passed layer "$branch"
    return 0
  fi
  tip=$(project_stack_remote "$branch") || return 1
  while IFS= read -r layer; do
    top=$layer
    remote=$(project_stack_remote "$layer") || return 1
    if [ -n "$remote" ] && ! git merge-base --is-ancestor "$tip" "$remote"; then
      stale+=("$layer")
    elif ! project_stack_shipped "$layer" "$remote"; then
      unshipped+=("$layer")
    fi
  done <<<"$above"
  if [ "${#stale[@]}" -gt 0 ]; then
    project_stack_say changed layer "$branch" above "$(printf '%s\n' "${stale[@]}" | project_stack_join)"
  elif [ "${#unshipped[@]}" -gt 0 ]; then
    project_stack_say passed layer "$branch" next "${unshipped[0]}" worktree "$(project_stack_place "${unshipped[0]}")"
  else
    project_stack_say passed-below layer "$branch" top "$top" worktree "$(project_stack_place "$top")"
  fi
}

project_stack_place() {
  local worktree
  worktree=$(project_worktree_of . "$1")
  printf '%s\n' "${worktree:-a worktree of $1}"
}

project_stack_refuse_finish() {
  local number=$1 branch=$2 child_pr=$3 above layer remote list=() next="" top=""
  above=$(project_stack_above "$branch")
  if [ -z "$above" ]; then
    project_error "$(project_stack_say finish-elsewhere number "$number" child "$child_pr")"
  fi
  while IFS= read -r layer; do
    top=$layer
    remote=$(project_stack_remote "$layer")
    if project_stack_shipped "$layer" "$remote"; then
      list+=("$layer")
    else
      list+=("$layer (not shipped)")
      next=${next:-$layer}
    fi
  done <<<"$above"
  above=$(printf '%s\n' "${list[@]}" | project_stack_join)
  if [ -n "$next" ]; then
    project_error "$(project_stack_say finish-unshipped number "$number" above "$above" next "$next" worktree "$(project_stack_place "$next")")"
  fi
  project_error "$(project_stack_say finish-lower number "$number" above "$above" top "$top" worktree "$(project_stack_place "$top")")"
}

project_stack_print_status() {
  local branch=$1 dir=${2-.} parent pending children
  parent=$(project_stack_parent_of "$branch" "$dir")
  pending=$(project_stack_pending_of "$branch" "$dir")
  children=$(project_stack_above "$branch" "$dir")
  if [ -n "$parent" ]; then
    printf 'Below: %s\n' "$parent"
  fi
  if [ -n "$children" ]; then
    printf 'Above: %s\n' "$(printf '%s\n' "$children" | project_stack_join)"
  fi
  if [ -n "$pending" ]; then
    printf 'Pending: %s\n' "$pending"
  fi
}

project_default_branch() {
  local remote_head
  remote_head=$(git ls-remote --symref origin HEAD)
  if [[ "$remote_head" =~ ^ref:\ refs/heads/([^[:space:]]+)[[:space:]]+HEAD$'\n' ]]; then
    printf '%s\n' "${BASH_REMATCH[1]}"
  else
    project_error "origin has no default branch. Push the initial project before starting work."
  fi
}

project_stack_remote() {
  local layer=$1 sha
  sha=$(git ls-remote origin "refs/heads/$layer" | cut -f1) ||
    project_error "Could not read origin's $layer."
  if [ -n "$sha" ] && ! git cat-file -e "$sha^{commit}" 2>/dev/null; then
    git fetch -q origin "refs/heads/$layer" || project_error "Could not fetch origin's $layer."
  fi
  printf '%s\n' "$sha"
}

project_patch_key() {
  local dir=$1 commit=$2 diff
  diff=$(git -C "$dir" diff-tree -p --unified=0 --binary --src-prefix=a/ --dst-prefix=b/ --full-index --no-renames --no-ext-diff --no-textconv --no-commit-id -r --root "$commit") || return 1
  printf '%s\n' "$diff" |
    awk '/^index / || /^@@ / || /^ / { next } { print }' |
    git -C "$dir" hash-object --stdin
}

project_commits_without_patch() {
  local dir=$1 upstream=$2 tip=$3 commit key present_list candidates merges
  local -A present=()
  [ "$upstream" != "$tip" ] || return 0
  merges=$(git -C "$dir" log --merges --format='  %h %s' "$upstream..$tip" 2>/dev/null) || return 1
  present_list=$(git -C "$dir" rev-list --no-merges "$tip..$upstream" 2>/dev/null) || return 1
  candidates=$(git -C "$dir" rev-list --no-merges "$upstream..$tip" 2>/dev/null) || return 1
  [ -n "$merges" ] && printf '%s\n' "$merges"
  while IFS= read -r commit; do
    [ -n "$commit" ] || continue
    key=$(project_patch_key "$dir" "$commit") || return 1
    present[$key]=$(( ${present[$key]-0} + 1 ))
  done <<<"$present_list"
  while IFS= read -r commit; do
    [ -n "$commit" ] || continue
    key=$(project_patch_key "$dir" "$commit") || return 1
    if [ "${present[$key]-0}" -gt 0 ]; then
      present[$key]=$(( present[$key] - 1 ))
    else
      git -C "$dir" show -s --format='  %h %s' "$commit" || return 1
    fi
  done <<<"$candidates"
}

project_stack_unshipped() {
  local local_sha=$1 remote_sha=$2 lacking
  git merge-base --is-ancestor "$local_sha" "$remote_sha" && return 1
  lacking=$(project_commits_without_patch . "$remote_sha" "$local_sha") || return 0
  [ -n "$lacking" ]
}

project_stack_tip() {
  local layer=$1 local_sha remote_sha
  local_sha=$(git rev-parse --verify --quiet "refs/heads/$layer^{commit}" || true)
  remote_sha=$(project_stack_remote "$layer")
  if [ -n "$remote_sha" ] && { [ -z "$local_sha" ] || ! project_stack_unshipped "$local_sha" "$remote_sha"; }; then
    printf '%s\n' "$remote_sha"
  elif [ -n "$local_sha" ]; then
    printf '%s\n' "$local_sha"
  else
    project_error "Layer $layer exists neither locally nor on origin."
  fi
}

project_stack_record_parent() {
  local branch=$1 parent=$2 default=$3
  if [ "$parent" = "$default" ]; then
    git config --local --unset-all "branch.$branch.projectStackParent" 2>/dev/null || true
  else
    git config --local "branch.$branch.projectStackParent" "$parent"
  fi
}

project_stack_onto() {
  local branch=$1 parent=$2 default=$3 base target
  if [ "$parent" = "$default" ]; then
    target=$(project_stack_remote "$default")
    [ -n "$target" ] || project_error "origin has no $default branch."
  else
    target=$(project_stack_tip "$parent")
  fi
  base=$(git config --local --get "branch.$branch.projectStackBase" 2>/dev/null || true)
  if [ -z "$base" ] || ! git cat-file -e "$base^{commit}" 2>/dev/null || ! git merge-base --is-ancestor "$base" HEAD; then
    base=$(git merge-base HEAD "$target") || project_error "$branch shares no history with $parent."
  fi
  if git merge-base --is-ancestor "$target" HEAD && git merge-base --is-ancestor "$base" "$target"; then
    project_stack_record_parent "$branch" "$parent" "$default"
    git config --local "branch.$branch.projectStackBase" "$target"
    return 0
  fi
  if ! git rebase -q --onto "$target" "$base" >&2; then
    project_error "Restacking $branch onto $parent conflicts. Resolve the conflicts here, run git rebase --continue, then re-run this same command with the same arguments (project stack restack $parent, or project ship --base $parent '<intent>'); git rebase --abort puts $branch back on its old base."
  fi
  project_stack_record_parent "$branch" "$parent" "$default"
  git config --local "branch.$branch.projectStackBase" "$target"
  printf 'Restacked %s onto %s.\n' "$branch" "$parent" >&2
}

project_stack_check_parent() {
  local branch=$1 parent=$2 default=$3 layer seen
  if [[ "$parent" == -* ]] || ! git check-ref-format "refs/heads/$parent"; then
    project_error "Use a valid layer branch name."
  fi
  [ "$parent" != "$branch" ] || project_error "$branch cannot sit on itself."
  layer=$parent
  seen=" "
  while [ -n "$layer" ] && [ "$layer" != "$default" ]; do
    [ "$layer" != "$branch" ] || project_error "$parent already sits above $branch; restacking would make a loop."
    case "$seen" in *" $layer "*) break ;; esac
    seen+="$layer "
    layer=$(project_stack_parent_of "$layer")
  done
}

project_worktree_lock() {
  local dir=${1-.} lock
  lock=$(git -C "$dir" rev-parse --path-format=absolute --git-path project.lock) ||
    project_error "Could not read the worktree at $dir."
  exec 8>"$lock"
  flock -w 300 8 || project_error "Another project command is still preparing this worktree; run this again when it finishes."
}

project_worktree_unlock() {
  flock -u 8
  exec 8>&-
}

project_rebase_guard() {
  local state head
  for state in rebase-merge rebase-apply; do
    state=$(git rev-parse --git-path "$state")
    [ -d "$state" ] || continue
    head=$(cat "$state/head-name" 2>/dev/null || true)
    head=${head#refs/heads/}
    project_error "A rebase is in progress on ${head:-this branch}: finish it with git rebase --continue or undo it with git rebase --abort, then re-run."
  done
}

project_stack_restack() {
  [ "$#" -le 1 ] || project_error "$(project_usage stack)"
  local root primary branch parent default sprint_goal
  root=$(git rev-parse --show-toplevel)
  primary=$(project_primary)
  [ "$root" != "$primary" ] || project_error "Run project stack restack from a layer's worktree, not the primary checkout."
  project_worktree_lock
  project_rebase_guard
  branch=$(git symbolic-ref --short --quiet HEAD) || project_error "Run project stack restack on a named branch."
  sprint_goal=$(project_sprint_of "$branch")
  if [ -n "$sprint_goal" ]; then
    project_error "$branch is a sprint part of sprint/$sprint_goal and stays on sprint/$sprint_goal. Dependent parts start after the part they need lands."
  fi
  project_sprint_refuse_unlabelled_part "$branch"
  [ -z "$(git status --porcelain)" ] || project_error "Commit or clean changes in $branch before restacking it."
  default=$(project_default_branch)
  [ "$branch" != "$default" ] || project_error "The default branch is not a layer."
  if [ "$#" -eq 1 ]; then
    parent=$1
    project_stack_check_parent "$branch" "$parent" "$default"
  else
    parent=$(project_stack_parent_of "$branch")
    [ -n "$parent" ] || parent=$default
  fi
  project_stack_onto "$branch" "$parent" "$default"
}

project_ship_pending_guard() {
  local branch=$1 force=$2 pending
  [ "$force" != true ] || return 0
  pending=$(project_stack_pending_of "$branch")
  if [ -n "$pending" ]; then
    project_error "$branch has pending dependent work: $pending. Clear it with 'project stack clear' before shipping, or pass --force."
  fi
}

project_ship_restack() {
  local branch=$1 requested=${2-} parent remote local_sha default
  if [ -n "$requested" ]; then
    default=$(project_default_branch)
    project_stack_check_parent "$branch" "$requested" "$default"
    if [ "$requested" = "$default" ]; then
      project_stack_onto "$branch" "$default" "$default"
      return 0
    fi
    parent=$requested
  else
    parent=$(project_stack_parent_of "$branch")
  fi
  [ -n "$parent" ] || return 0
  default=${default:-$(project_default_branch)}
  remote=$(project_stack_remote "$parent")
  [ -n "$remote" ] ||
    project_error "Ship $parent first: a layer ships after the layer below it is pushed. If $parent has merged, put $branch at the bottom with: project stack restack $default"
  local_sha=$(git rev-parse --verify --quiet "refs/heads/$parent^{commit}" || true)
  if [ -n "$local_sha" ] && project_stack_unshipped "$local_sha" "$remote"; then
    project_error "$parent has commits origin lacks. Ship $parent again first, then ship $branch."
  fi
  project_stack_onto "$branch" "$parent" "$default"
}

project_stack_print_prs() {
  local branch=$1 below=$2 repo layer pr current child children base default_branch seen=" " failed=" " down="" head_failed
  local -a queue=()
  local i=0
  repo=$( (project_repo) 2>/dev/null) || return 0
  printf 'Pull requests, bottom to top:\n'
  while IFS= read -r layer; do
    [ -n "$layer" ] || continue
    case "$seen" in *" $layer "*) continue ;; esac
    seen+="$layer "
    queue+=("$layer")
  done < <(printf '%s\n' "$below" "$branch"; project_stack_above "$branch")
  while [ "$i" -lt "${#queue[@]}" ]; do
    current=${queue[i]}
    i=$((i + 1))
    if ! children=$(gh api --hostname github.com "repos/$repo/pulls?state=open&base=$(jq -rn --arg v "$current" '$v | @uri')&per_page=100" --jq '.[].head.ref' 2>/dev/null); then
      failed+="$current "
      continue
    fi
    while IFS= read -r child; do
      [ -n "$child" ] || continue
      case "$seen" in *" $child "*) continue ;; esac
      seen+="$child "
      queue+=("$child")
    done <<<"$children"
  done
  current=${queue[0]}
  while :; do
    if ! pr=$(gh api --hostname github.com "repos/$repo/pulls?state=open&head=${repo%%/*}:$current" --jq '.[0] // empty' 2>/dev/null); then
      failed+="$current "
      break
    fi
    [ -n "$pr" ] || break
    base=$(jq -r '.base.ref // empty' <<<"$pr" 2>/dev/null) || base=""
    default_branch=$(jq -r '.base.repo.default_branch // empty' <<<"$pr" 2>/dev/null) || default_branch=""
    if [ -z "$base" ] || [ "$base" = "$default_branch" ]; then
      break
    fi
    case "$seen" in *" $base "*) break ;; esac
    seen+="$base "
    down="$base"$'\n'"$down"
    current=$base
  done
  while IFS= read -r layer; do
    [ -n "$layer" ] || continue
    head_failed=false
    if ! pr=$(gh api --hostname github.com "repos/$repo/pulls?state=open&head=${repo%%/*}:$layer" --jq '.[0] // empty' 2>/dev/null); then
      printf '  %s: PR unknown (GitHub query failed)\n' "$layer"
      head_failed=true
    elif [ -z "$pr" ]; then
      printf '  %s: no open PR\n' "$layer"
    else
      jq -r --arg layer "$layer" '"  \($layer): #\(.number) \(if .draft then "draft" else "ready" end), on \(.base.ref), head \(.head.sha)"' <<<"$pr"
    fi
    if [ "$head_failed" = false ]; then
      case "$failed" in
        *" $layer "*) printf '  %s: PR unknown (GitHub query failed); listing may be incomplete\n' "$layer" ;;
      esac
    fi
  done < <(printf '%s' "$down"; printf '%s\n' "${queue[@]}")
}

project_stack() {
  local sub=${1-status} root primary branch below
  [ "$#" -eq 0 ] || shift
  root=$(git rev-parse --show-toplevel)
  primary=$(project_primary)
  case "$sub" in
    status)
      [ "$#" -eq 0 ] || project_error "$(project_usage stack)"
      branch=$(git symbolic-ref --short --quiet HEAD) || project_error "Run project stack on a named branch."
      printf 'Branch: %s\n' "$branch"
      below=$(project_stack_below "$branch")
      if [ -n "$below" ]; then
        printf 'Stack: %s -> %s\n' "$(printf '%s\n' "$below" | jq -r -R -s 'split("\n") | map(select(length > 0)) | join(" -> ")')" "$branch"
      fi
      project_stack_print_status "$branch"
      project_stack_print_prs "$branch" "$below"
      ;;
    restack)
      project_stack_restack "$@"
      ;;
    pending)
      [ "$#" -eq 1 ] && [[ "$1" =~ [^[:space:]] ]] || project_error "$(project_usage stack)"
      [ "$root" != "$primary" ] || project_error "Run project stack from a layer's worktree, not the primary checkout."
      branch=$(git symbolic-ref --short --quiet HEAD) || project_error "Run project stack on a named branch."
      git config --local "branch.$branch.projectPending" "$1"
      printf 'Recorded pending work on %s: %s\n' "$branch" "$1"
      ;;
    clear)
      [ "$#" -eq 0 ] || project_error "$(project_usage stack)"
      [ "$root" != "$primary" ] || project_error "Run project stack from a layer's worktree, not the primary checkout."
      branch=$(git symbolic-ref --short --quiet HEAD) || project_error "Run project stack on a named branch."
      git config --local --unset-all "branch.$branch.projectPending" 2>/dev/null || true
      printf 'Cleared pending work on %s.\n' "$branch"
      ;;
    *)
      project_error "$(project_usage stack)"
      ;;
  esac
}
