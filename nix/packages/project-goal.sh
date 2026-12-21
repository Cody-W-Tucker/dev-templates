project_record_goal() {
  git config --local "branch.$1.projectGoal" "$2"
}

project_goal_of() {
  local branch=$1 dir=${2-.}
  git -C "$dir" config --local --get "branch.$branch.projectGoal" 2>/dev/null || true
}

project_goal_pending_of() {
  local branch=$1 dir=${2-.}
  git -C "$dir" config --local --get "branch.$branch.projectPending" 2>/dev/null || true
}

project_goal_workers() {
  local goal=$1 dir=${2-.} line key value worker
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    key=${line%% *}
    value=${line#* }
    [ "$value" = "$goal" ] || continue
    worker=${key#branch.}
    worker=${worker%.projectgoal}
    if git -C "$dir" show-ref --verify --quiet "refs/heads/$worker"; then
      printf '%s\n' "$worker"
    fi
  done < <(git -C "$dir" config --local --get-regexp '^branch\..*\.projectgoal$' 2>/dev/null || true)
}

project_goal_print_status() {
  local branch=$1 dir=${2-.} goal pending workers worker_list
  goal=$(project_goal_of "$branch" "$dir")
  pending=$(project_goal_pending_of "$branch" "$dir")
  workers=$(project_goal_workers "$branch" "$dir")
  if [ -n "$goal" ]; then
    printf 'Goal:  %s\n' "$goal"
  fi
  if [ -n "$workers" ]; then
    worker_list=$(printf '%s\n' "$workers" | jq -r -R -s 'split("\n") | map(select(length > 0)) | join(", ")')
    printf 'Workers: %s\n' "$worker_list"
  fi
  if [ -n "$pending" ]; then
    printf 'Pending: %s\n' "$pending"
  fi
}

project_ship_goal_guard() {
  local branch=$1 force=${2-false} goal primary goal_worktree workers worker_list pending
  [ "$force" != true ] || return 0
  goal=$(project_goal_of "$branch")
  if [ -n "$goal" ]; then
    primary=$(project_primary)
    goal_worktree=$(git -C "$primary" worktree list --porcelain |
      awk -v ref="branch refs/heads/$goal" '/^worktree /{path=substr($0, 10)} $0 == ref {print path}')
    if [ -n "$goal_worktree" ] && [ "$goal_worktree" != "$primary" ]; then
      project_error "$branch is a worker branch for goal $goal; do not ship it directly. Integrate it from $goal_worktree with: project integrate $branch"
    elif [ "$goal_worktree" = "$primary" ]; then
      project_error "$branch is a worker branch for goal $goal; do not ship it directly. $goal is checked out at the primary checkout, where project integrate cannot run. Check $goal out in its own worktree to integrate it with: project integrate $branch, or pass --force to ship this branch directly."
    elif git show-ref --verify --quiet "refs/heads/$goal"; then
      project_error "$branch is a worker branch for goal $goal; do not ship it directly. $goal has no worktree. Create one with: wt switch $goal, then integrate it there with: project integrate $branch, or pass --force to ship this branch directly."
    else
      project_error "$branch is a worker branch for goal $goal; do not ship it directly, and $goal no longer exists to integrate into. Pass --force to ship this branch directly."
    fi
  fi
  workers=$(project_goal_workers "$branch")
  if [ -n "$workers" ]; then
    worker_list=$(printf '%s\n' "$workers" | jq -r -R -s 'split("\n") | map(select(length > 0)) | join(", ")')
    project_error "$branch has unintegrated worker branches ($worker_list). Integrate them with 'project integrate <worker>' before shipping, or pass --force."
  fi
  pending=$(project_goal_pending_of "$branch")
  if [ -n "$pending" ]; then
    project_error "$branch has pending dependent work: $pending. Clear it with 'project goal clear' before shipping, or pass --force."
  fi
}

project_goal() {
  [ "$#" -ge 1 ] || project_error "$(project_usage goal)"
  local sub=$1 root primary branch
  shift
  root=$(git rev-parse --show-toplevel)
  primary=$(project_primary)
  branch=$(git symbolic-ref --short --quiet HEAD) || project_error "Run project goal on a named branch."
  case "$sub" in
    pending)
      [ "$#" -eq 1 ] && [[ "$1" =~ [^[:space:]] ]] || project_error "$(project_usage goal)"
      [ "$root" != "$primary" ] || project_error "Run project goal from a branch worktree, not the primary checkout."
      git config --local "branch.$branch.projectPending" "$1"
      printf 'Recorded pending work on %s: %s\n' "$branch" "$1"
      ;;
    clear)
      [ "$#" -eq 0 ] || project_error "$(project_usage goal)"
      [ "$root" != "$primary" ] || project_error "Run project goal from a branch worktree, not the primary checkout."
      git config --local --unset-all "branch.$branch.projectPending" 2>/dev/null || true
      printf 'Cleared pending work on %s.\n' "$branch"
      ;;
    status)
      [ "$#" -eq 0 ] || project_error "$(project_usage goal)"
      printf 'Branch: %s\n' "$branch"
      project_goal_print_status "$branch"
      ;;
    *)
      project_error "$(project_usage goal)"
      ;;
  esac
}
