usage() {
  cat <<'EOF'
Usage: playbook-harness turn [--hook=claude|antigravity|text] [DIR]
       playbook-harness lsp

Every coding agent harness calls this; the project decides what it checks.

turn  When an agent turn ends and any tracked or untracked file differs
      from the previous turn's recorded state, run the project's end-of-turn
      check and hand its report back to the agent. When a .nix file or
      flake.lock changed it runs nix run .#turn-check with
      PLAYBOOK_TURN_NIX_CHANGED=1. Otherwise it runs the playbook's
      format-only check with the project's formatter, resolved once per Nix
      state and cached, and PLAYBOOK_TURN_NIX_CHANGED=0. An unchanged state
      is checked once, a turn that ends while a check still runs starts
      none, a check that takes longer than PLAYBOOK_TURN_TIMEOUT seconds
      (default 270) is stopped, and nothing runs inside a No Mistakes
      pipeline or in a project without a turn-check package. The check
      exits 1 with its report on stdout when the agent must act, and 0
      otherwise; anything it prints on success reaches the person.

        --hook=claude       Answer as a Claude Code or Codex Stop hook.
        --hook=antigravity  Read an Antigravity Stop event on stdin and answer it.
        --hook=text         Print the report and exit 1 when the agent must act.

lsp   Start the ast-grep language server with the project's rules: the
      playbook baseline checks/playbook.yml names plus checks/rules when
      the project keeps checks/, its own sgconfig.yml otherwise, and no
      rules in any other project.
EOF
}

untracked_manifest() {
  local root=$1
  shift
  (
    cd "$root" || exit 1
    local entries=() files=() file
    if [ "$#" -gt 0 ]; then
      mapfile -d '' entries < <(git ls-files -z --others --exclude-standard -- "$@" | sort -zu)
    else
      mapfile -d '' entries < <(git ls-files -z --others --exclude-standard | sort -zu)
    fi
    for file in "${entries[@]}"; do
      if [ -f "$file" ] && [ -r "$file" ]; then
        files+=("$file")
      fi
    done
    if [ "${#entries[@]}" -gt 0 ]; then
      printf '%s\n' "${entries[@]}"
    fi
    if [ "${#files[@]}" -gt 0 ]; then
      sha256sum -- "${files[@]}"
    fi
  ) 2>/dev/null
}

diff_base() {
  if git -C "$1" rev-parse --verify -q HEAD >/dev/null 2>&1; then
    printf 'HEAD\n'
  else
    printf '4b825dc642cb6eb9a060e54bf8d69288fbee4904\n'
  fi
}

files_manifest() {
  {
    git -C "$1" rev-parse HEAD 2>/dev/null || true
    git -C "$1" diff --binary "$(diff_base "$1")"
    untracked_manifest "$1"
  } | sha256sum | cut -d' ' -f1
}

nix_manifest() {
  {
    git -C "$1" ls-files -s -- '*.nix' 'flake.lock' 2>/dev/null || true
    git -C "$1" diff --binary "$(diff_base "$1")" -- '*.nix' 'flake.lock'
    untracked_manifest "$1" '*.nix' 'flake.lock'
  } | sha256sum | cut -d' ' -f1
}

quiet() {
  grep -vE '^(warning: Git tree .* is dirty|copying path |building |these [0-9]+ (derivations|paths) will be|this (derivation|path) will be|  /nix/store/|evaluating |unpacking |downloading )' || true
}

remaining_time() {
  local left=$((turn_deadline - $(date +%s)))
  [ "$left" -gt 0 ] || left=1
  printf '%s\n' "$left"
}

answer() {
  local format=$1 problem=$2 report=$3
  [[ $report == *[![:space:]]* ]] || return 0
  if [ "$problem" = 1 ]; then
    report="The project's end-of-turn check found problems. Fix them, or explain why they are expected:"$'\n\n'"$report"
    case $format in
      claude) jq -n --arg reason "$report" '{decision: "block", reason: $reason}' ;;
      antigravity) jq -n --arg reason "$report" '{decision: "continue", reason: $reason}' ;;
      *)
        printf '%s\n' "$report"
        return 1
        ;;
    esac
    return 0
  fi
  case $format in
    claude) jq -n --arg message "$report" '{systemMessage: $message}' ;;
    antigravity) ;;
    *) printf '%s\n' "$report" ;;
  esac
}

turn() {
  local format=text dir=$PWD arg event root state manifest_all manifest_nix all_changed nix_changed work status problem report limit lock
  local cache_key cache_has cache_formatter cache_ok system resolve formatter_out formatter_main check_desc turn_deadline
  [ -z "${NO_MISTAKES_GATE:-}" ] || return 0
  for arg; do
    case $arg in
      --hook=claude | --hook=antigravity | --hook=text) format=${arg#--hook=} ;;
      --hook=*)
        echo "playbook-harness: unknown hook format ${arg#--hook=}" >&2
        return 2
        ;;
      *) dir=$arg ;;
    esac
  done

  case $format in
    claude)
      event=$(cat || true)
      dir=$(jq -r --arg dir "$dir" '.cwd // $dir' <<<"$event" 2>/dev/null || printf '%s' "$dir")
      ;;
    antigravity)
      event=$(cat || true)
      [ "$(jq -r '.terminationReason // ""' <<<"$event" 2>/dev/null)" = model_stop ] || return 0
      dir=$(jq -r --arg dir "$dir" '.workspacePaths[0] // $dir' <<<"$event")
      ;;
  esac

  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 0
  [ -f "$root/flake.nix" ] || return 0
  state=${XDG_STATE_HOME:-$HOME/.local/state}/playbook/turn/$(printf '%s' "$root" | sha256sum | cut -c1-16)
  mkdir -p "$state"
  manifest_all=$(files_manifest "$root")
  manifest_nix=$(nix_manifest "$root")
  exec {lock}>"$state/lock"
  flock -n "$lock" || return 0
  if [ ! -f "$state/files-manifest" ] || [ ! -f "$state/nix-manifest" ]; then
    printf '%s' "$manifest_all" >"$state/files-manifest"
    printf '%s' "$manifest_nix" >"$state/nix-manifest"
    return 0
  fi
  all_changed=0
  nix_changed=0
  if [ "$(cat "$state/files-manifest")" != "$manifest_all" ]; then
    all_changed=1
  fi
  if [ "$(cat "$state/nix-manifest")" != "$manifest_nix" ]; then
    nix_changed=1
  fi
  if [ "$all_changed" -eq 0 ] && [ "$nix_changed" -eq 0 ]; then
    return 0
  fi
  printf '%s' "$manifest_all" >"$state/files-manifest"
  printf '%s' "$manifest_nix" >"$state/nix-manifest"

  limit=${PLAYBOOK_TURN_TIMEOUT:-270}
  turn_deadline=$(( $(date +%s) + limit ))
  work=$(mktemp -d)
  : >"$work/out"
  : >"$work/err"
  status=0
  if [ "$nix_changed" -eq 1 ]; then
    check_desc="nix run .#turn-check"
    (cd "$root" && PLAYBOOK_TURN_NIX_CHANGED=1 timeout --kill-after=10 "$(remaining_time)" nix run --option warn-dirty false "$root#turn-check") >"$work/out" 2>"$work/err" </dev/null || status=$?
  else
    cache_key=
    cache_has=0
    cache_formatter=
    if [ -f "$state/cache" ]; then
      {
        IFS= read -r cache_key || true
        IFS= read -r cache_has || true
        IFS= read -r cache_formatter || true
      } <"$state/cache"
    fi
    resolve=1
    cache_ok=0
    if [ "$cache_key" = "$manifest_nix" ] && { [ "$cache_has" = 0 ] || [ "$cache_has" = 1 ]; }; then
      if [ "$cache_has" = 0 ] || [ -z "$cache_formatter" ] || [ -x "$cache_formatter" ]; then
        cache_ok=1
      fi
    fi
    if [ "$cache_ok" -eq 0 ]; then
      cache_has=0
      cache_formatter=
      system=$(timeout --kill-after=10 "$(remaining_time)" nix eval --raw --impure --expr builtins.currentSystem 2>/dev/null) || resolve=0
      if [ "$resolve" -eq 1 ]; then
        if timeout --kill-after=10 "$(remaining_time)" nix eval --json --option warn-dirty false "$root#packages.$system" --apply 'p: builtins.hasAttr "turn-check" p' >"$work/has" 2>"$work/has.err"; then
          :
        elif grep -q "does not provide attribute" "$work/has.err"; then
          : >"$work/has"
        else
          resolve=0
        fi
      fi
      if [ "$resolve" -eq 1 ] && [ "$(cat "$work/has")" = true ]; then
        cache_has=1
      fi
      if [ "$resolve" -eq 1 ] && [ "$cache_has" -eq 1 ]; then
        if timeout --kill-after=10 "$(remaining_time)" nix eval --json --option warn-dirty false "$root#formatter.$system" --apply 'f: { out = f.outPath; main = f.meta.mainProgram or ""; }' >"$work/formatter" 2>"$work/formatter.err"; then
          formatter_out=$(jq -r '.out // ""' "$work/formatter")
          formatter_main=$(jq -r '.main // ""' "$work/formatter")
          if [ -z "$formatter_out" ]; then
            resolve=0
          elif timeout --kill-after=10 "$(remaining_time)" nix build --no-link --print-out-paths --option warn-dirty false "$root#formatter.$system" >"$work/build.out" 2>"$work/build.err"; then
            formatter_out=$(head -n 1 "$work/build.out")
            if [ -z "$formatter_main" ]; then
              local -a bins=()
              local candidate
              for candidate in "$formatter_out"/bin/*; do
                if [ -f "$candidate" ] && [ -x "$candidate" ]; then
                  bins+=("${candidate##*/}")
                fi
              done
              if [ "${#bins[@]}" -eq 1 ]; then
                formatter_main=${bins[0]}
              fi
            fi
            if [ -n "$formatter_main" ] && [ -x "$formatter_out/bin/$formatter_main" ]; then
              cache_formatter="$formatter_out/bin/$formatter_main"
            else
              resolve=0
            fi
          elif grep -q "does not provide attribute" "$work/build.err"; then
            cache_formatter=
          else
            resolve=0
          fi
        elif grep -q "does not provide attribute" "$work/formatter.err"; then
          cache_formatter=
        else
          resolve=0
        fi
      fi
      if [ "$resolve" -eq 1 ]; then
        printf '%s\n%s\n%s\n' "$manifest_nix" "$cache_has" "$cache_formatter" >"$state/cache"
      fi
    fi
    if [ "$resolve" -eq 0 ]; then
      check_desc="nix run .#turn-check"
      (cd "$root" && PLAYBOOK_TURN_NIX_CHANGED=0 timeout --kill-after=10 "$(remaining_time)" nix run --option warn-dirty false "$root#turn-check") >"$work/out" 2>"$work/err" </dev/null || status=$?
    elif [ "$cache_has" -eq 1 ]; then
      check_desc="playbook-turn-check"
      (cd "$root" && PLAYBOOK_TURN_NIX_CHANGED=0 PLAYBOOK_TURN_FORMATTER="$cache_formatter" timeout --kill-after=10 "$(remaining_time)" playbook-turn-check) >"$work/out" 2>"$work/err" </dev/null || status=$?
    fi
  fi
  manifest_all=$(files_manifest "$root")
  manifest_nix=$(nix_manifest "$root")
  printf '%s' "$manifest_all" >"$state/files-manifest"
  printf '%s' "$manifest_nix" >"$state/nix-manifest"
  exec {lock}>&-

  problem=0
  if [ "$status" -eq 124 ] || [ "$status" -eq 137 ]; then
    report="$check_desc did not finish within ${limit}s and was stopped; this state is not checked again until the project changes."
  elif [ "$status" -eq 0 ]; then
    report=$(cat "$work/out")
  elif [ ! -s "$work/out" ] && grep -q "does not provide attribute" "$work/err"; then
    report=""
  else
    problem=1
    report=$(
      cat "$work/out"
      quiet <"$work/err" | tail -n 60
    )
    [[ $report == *[![:space:]]* ]] || report="$check_desc exited with status $status and printed no report."
  fi
  rm -rf "$work"
  answer "$format" "$problem" "$report"
}

lsp() {
  local root
  root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
  cd "$root"
  if [ -f checks/playbook.yml ] || [ -f checks/sgconfig.yml ] || [ -d checks/rules ]; then
    exec playbook-lsp
  elif [ -f sgconfig.yml ]; then
    exec ast-grep lsp
  fi
  exec ast-grep lsp --config "$PLAYBOOK_EMPTY_SGCONFIG"
}

case "${1:-}" in
  turn)
    shift
    turn "$@"
    ;;
  lsp) lsp ;;
  -h | --help) usage ;;
  *)
    usage >&2
    exit 2
    ;;
esac
