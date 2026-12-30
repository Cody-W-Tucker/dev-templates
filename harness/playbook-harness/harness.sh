usage() {
  cat <<'EOF'
Usage: playbook-harness turn [--hook=claude|antigravity|text] [DIR]
       playbook-harness edit [--nib] [--hook=claude|antigravity|text] [FILE...]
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

edit  After an agent edits files, print the project's ast-grep rules those
      files break, read as lsp reads them, and nib's syntax, correctness and
      dead-code warnings for .nix files, under the project's .nib.toml. It
      prints nothing when the files pass, and always exits 0.

        --nib               Report nib only, for a harness whose language
                            server already shows the project's rules.
        --hook=claude       Read a Claude Code PostToolUse event on stdin and
                            add the report to the agent's context.
        --hook=antigravity  Read an Antigravity PostToolUse event on stdin and
                            append the report to the edit's result.
        --hook=text         Print the report.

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

upstream_base() {
  local branch base
  branch=$(git -C "$1" symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
  base=$(git -C "$1" merge-base HEAD "$branch" 2>/dev/null || git -C "$1" rev-parse -q --verify HEAD 2>/dev/null || true)
  if [ -n "$base" ]; then
    printf '%s\n' "$base"
  else
    printf '4b825dc642cb6eb9a060e54bf8d69288fbee4904\n'
  fi
}

nix_differs_from_base() {
  local base
  base=$(upstream_base "$1")
  [ -n "$(git -C "$1" diff --name-only "$base" -- '*.nix' 'flake.lock' 2>/dev/null)" ] && return 0
  [ -n "$(git -C "$1" ls-files --others --exclude-standard -- '*.nix' 'flake.lock' 2>/dev/null)" ]
}

bounded() {
  local fd=$lock
  local seconds=$1
  shift
  timeout --kill-after=10 "$seconds" bash -c "exec $fd>&-; exec \"\$@\"" bash "$@"
}

quiet() {
  grep -vE '^(warning: Git tree .* is dirty|copying path |building |these [0-9]+ (derivations|paths) will be|this (derivation|path) will be|  /nix/store/|evaluating |unpacking |downloading )' || true
}

remaining_time() {
  local left=$((turn_deadline - $(date +%s)))
  [ "$left" -gt 0 ] || left=1
  printf '%s\n' "$left"
}

record_phase() {
  local desc=$1 phase_status=$2 phase_out=$3 phase_err=$4 part
  if [ "$phase_status" -eq 124 ] || [ "$phase_status" -eq 137 ]; then
    timed_out=1
    part="$desc did not finish within ${limit}s and was stopped; this state is not checked again until the project changes."
  elif [ "$phase_status" -eq 0 ]; then
    part=$(cat "$phase_out")
  elif [ ! -s "$phase_out" ] && grep -q "does not provide attribute" "$phase_err"; then
    part=""
  else
    problem=1
    part=$(
      cat "$phase_out"
      quiet <"$phase_err" | tail -n 60
    )
    [[ $part == *[![:space:]]* ]] || part="$desc exited with status $phase_status and printed no report."
  fi
  [[ $part == *[![:space:]]* ]] || return 0
  if [[ $report == *[![:space:]]* ]]; then
    report+=$'\n\n'$part
  else
    report=$part
  fi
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
  local format=text dir=$PWD arg event root state manifest_all manifest_nix all_changed nix_changed work problem report limit lock
  local cache_key cache_has cache_formatter cache_ok system resolve formatter_out formatter_main check_desc turn_deadline
  local fmt_status eval_status timed_out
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
  exec {lock}>"$state/lock"
  flock -n "$lock" || {
    exec {lock}>&-
    return 0
  }
  manifest_all=$(files_manifest "$root")
  manifest_nix=$(nix_manifest "$root")
  all_changed=0
  nix_changed=0
  if [ ! -f "$state/files-manifest" ] || [ ! -f "$state/nix-manifest" ]; then
    if nix_differs_from_base "$root"; then
      all_changed=1
      nix_changed=1
    else
      printf '%s' "$manifest_all" >"$state/files-manifest"
      printf '%s' "$manifest_nix" >"$state/nix-manifest"
      exec {lock}>&-
      return 0
    fi
  else
    if [ "$(cat "$state/files-manifest")" != "$manifest_all" ]; then
      all_changed=1
    fi
    if [ "$(cat "$state/nix-manifest")" != "$manifest_nix" ]; then
      nix_changed=1
    fi
    if [ "$all_changed" -eq 0 ] && [ "$nix_changed" -eq 0 ]; then
      exec {lock}>&-
      return 0
    fi
  fi
  printf '%s' "$manifest_all" >"$state/files-manifest"
  printf '%s' "$manifest_nix" >"$state/nix-manifest"

  limit=${PLAYBOOK_TURN_TIMEOUT:-270}
  turn_deadline=$(( $(date +%s) + limit ))
  work=$(mktemp -d)
  : >"$work/fmt.out"
  : >"$work/fmt.err"
  : >"$work/eval.out"
  : >"$work/eval.err"
  fmt_status=0
  eval_status=0
  timed_out=0
  problem=0
  report=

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
    system=$(bounded "$(remaining_time)" nix eval --raw --impure --expr builtins.currentSystem 2>/dev/null) || resolve=0
    if [ "$resolve" -eq 1 ]; then
      if bounded "$(remaining_time)" nix eval --json --option warn-dirty false "$root#packages.$system" --apply 'p: builtins.hasAttr "turn-check" p' >"$work/has" 2>"$work/has.err"; then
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
      if bounded "$(remaining_time)" nix eval --json --option warn-dirty false "$root#formatter.$system" --apply 'f: { out = f.outPath; main = f.meta.mainProgram or ""; }' >"$work/formatter" 2>"$work/formatter.err"; then
        formatter_out=$(jq -r '.out // ""' "$work/formatter")
        formatter_main=$(jq -r '.main // ""' "$work/formatter")
        if [ -z "$formatter_out" ]; then
          resolve=0
        elif [ -n "$formatter_main" ] && [ -x "$formatter_out/bin/$formatter_main" ]; then
          cache_formatter="$formatter_out/bin/$formatter_main"
        elif bounded "$(remaining_time)" nix build --no-link --print-out-paths --option warn-dirty false "$root#formatter.$system" >"$work/build.out" 2>"$work/build.err"; then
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
    (
      cd "$root"
      PLAYBOOK_TURN_NIX_CHANGED="$nix_changed" bounded "$(remaining_time)" nix run --option warn-dirty false "$root#turn-check"
    ) >"$work/eval.out" 2>"$work/eval.err" </dev/null || eval_status=$?
    record_phase "$check_desc" "$eval_status" "$work/eval.out" "$work/eval.err"
  elif [ "$cache_has" -eq 1 ]; then
    if [ -n "$cache_formatter" ]; then
      (
        cd "$root"
        PLAYBOOK_TURN_NIX_CHANGED=0 PLAYBOOK_TURN_FORMATTER="$cache_formatter" bounded "$(remaining_time)" playbook-turn-check
      ) >"$work/fmt.out" 2>"$work/fmt.err" </dev/null || fmt_status=$?
      if [ "$nix_changed" -eq 1 ]; then
        manifest_all=$(files_manifest "$root")
        manifest_nix=$(nix_manifest "$root")
        printf '%s' "$manifest_all" >"$state/files-manifest"
        printf '%s' "$manifest_nix" >"$state/nix-manifest"
        if [ "$resolve" -eq 1 ] && [ "$cache_has" -eq 1 ] && [ -n "$cache_formatter" ]; then
          printf '%s\n%s\n%s\n' "$manifest_nix" 1 "$cache_formatter" >"$state/cache"
        fi
      else
        manifest_all=$(files_manifest "$root")
        printf '%s' "$manifest_all" >"$state/files-manifest"
      fi
      record_phase "playbook-turn-check" "$fmt_status" "$work/fmt.out" "$work/fmt.err"
    fi
    if [ "$nix_changed" -eq 1 ] && [ "$timed_out" -eq 0 ]; then
      if [ -z "$cache_formatter" ]; then
        manifest_all=$(files_manifest "$root")
        manifest_nix=$(nix_manifest "$root")
        printf '%s' "$manifest_all" >"$state/files-manifest"
        printf '%s' "$manifest_nix" >"$state/nix-manifest"
      fi
      check_desc="nix run .#turn-check"
      (
        cd "$root"
        PLAYBOOK_TURN_NIX_CHANGED=1 PLAYBOOK_TURN_FORMATTER='' bounded "$(remaining_time)" nix run --option warn-dirty false "$root#turn-check"
      ) >"$work/eval.out" 2>"$work/eval.err" </dev/null || eval_status=$?
      record_phase "$check_desc" "$eval_status" "$work/eval.out" "$work/eval.err"
    fi
  fi
  exec {lock}>&-
  rm -rf "$work"
  answer "$format" "$problem" "$report"
}

diagnose_nix() {
  local root file=$1
  [[ $file == *.nix && -f $file ]] || return 0
  file=$(realpath -- "$file")
  root=$(git -C "$(dirname -- "$file")" rev-parse --show-toplevel 2>/dev/null) || return 0
  (
    cd "$root" || exit 0
    timeout 20 nib check --ignore style,deprecated --format errfmt -- "${file#"$root"/}" 2>/dev/null |
      grep -E '^[^ ].*:[0-9]+:[0-9]+: (error|warning): ' |
      head -n 20
  )
}

diagnose() {
  local root config file=$1
  [ -f "$file" ] || return 0
  file=$(realpath -- "$file")
  root=$(git -C "$(dirname -- "$file")" rev-parse --show-toplevel 2>/dev/null) || return 0
  (
    cd "$root" || exit 0
    if [ -f checks/playbook.yml ] || [ -f checks/sgconfig.yml ] || [ -d checks/rules ]; then
      config=$(playbook_sgconfig)
    elif [ -f sgconfig.yml ]; then
      config=$root/sgconfig.yml
    else
      exit 0
    fi
    timeout 20 ast-grep scan --config "$config" --json=stream -- "${file#"$root"/}" 2>/dev/null |
      jq -r 'select(.severity != "off") | "\(.file):\(.range.start.line + 1): \(.severity) [\(.ruleId)] \(.message)"' |
      head -n 20
  )
}

edit() {
  local format=text rules=1 arg event file report="" work index
  local files=()
  for arg; do
    case $arg in
      --nib) rules=0 ;;
      --hook=claude | --hook=antigravity | --hook=text) format=${arg#--hook=} ;;
      --hook=*)
        echo "playbook-harness: unknown hook format ${arg#--hook=}" >&2
        return 2
        ;;
      *) files+=("$arg") ;;
    esac
  done
  if [ "$format" = antigravity ]; then
    event=$(cat || true)
    mapfile -t files < <(jq -r 'select((.error // "") == "") | .toolCall.args.Path // empty | (fromjson? // .)' <<<"$event" 2>/dev/null || true)
  fi
  if [ "$format" = claude ]; then
    event=$(cat || true)
    mapfile -t files < <(jq -r '.tool_input.file_path // empty' <<<"$event" 2>/dev/null || true)
  fi
  if [ -z "${NO_MISTAKES_GATE:-}" ] && [ "${#files[@]}" -gt 0 ]; then
    work=$(mktemp -d)
    for index in "${!files[@]}"; do
      (
        file=${files[$index]}
        : >"$work/$index"
        if [ "$rules" -eq 1 ]; then
          diagnose "$file" >"$work/$index.rules" &
          rules_pid=$!
        fi
        diagnose_nix "$file" >"$work/$index.nix" &
        nix_pid=$!
        if [ "$rules" -eq 1 ]; then
          wait "$rules_pid" || true
        fi
        wait "$nix_pid" || true
        [ "$rules" -eq 0 ] || cat "$work/$index.rules" >>"$work/$index"
        cat "$work/$index.nix" >>"$work/$index"
      ) &
    done
    wait || true
    for index in "${!files[@]}"; do
      report+=$(cat "$work/$index")$'\n'
    done
    rm -rf "$work"
  fi
  if [[ $report == *[![:space:]]* ]]; then
    report="The edited files have problems. Fix what this edit introduced:"$'\n'"$(grep -v '^[[:space:]]*$' <<<"$report")"
    if [[ $report == *"[unused-named-parameter]"* ]]; then
      report+=$'\n'"A framework may read an argument by its name even when the body does not use it. Exempt that file in .nib.toml instead of removing the argument."
    fi
  else
    report=""
  fi
  if [ "$format" = antigravity ]; then
    if [ -n "$report" ]; then
      jq --arg report "$report" '{overwriteResult: ((.result // "") + "\n\n" + $report)}' <<<"$event"
    else
      echo '{}'
    fi
  elif [ -n "$report" ] && [ "$format" = claude ]; then
    jq -n --arg report "$report" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $report}}'
  elif [ -n "$report" ]; then
    printf '%s\n' "$report"
  fi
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
  edit)
    shift
    edit "$@"
    ;;
  lsp) lsp ;;
  -h | --help) usage ;;
  *)
    usage >&2
    exit 2
    ;;
esac
