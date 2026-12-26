project_check() {
  local log system status=0
  case "${1-}" in
    --flake)
      [[ $# == 2 && $2 =~ ^[a-zA-Z0-9_-]+$ ]] || project_error "$(project_usage check)"
      system=$(nix eval --impure --raw --expr builtins.currentSystem)
      set -- nix build --no-link --no-write-lock-file ".#checks.$system.$2"
      ;;
    --)
      shift
      [[ -n ${1-} ]] || project_error "$(project_usage check)"
      ;;
    *) project_error "$(project_usage check)" ;;
  esac
  log=$(mktemp -t project-check.XXXXXXXXXX)
  (exec -- "$@") >"$log" 2>&1 || status=$?
  jq -cn --argjson status "$status" --arg log "$log" '{status: $status, log: $log}'
  if ((status != 0)); then
    if (($(wc -l <"$log") <= 40)); then
      cut -b 1-512 "$log" >&2
    else
      grep -aEi '^(error|fatal|panic)(:|\[|[[:space:]][0-9])|[[:space:]]error [0-9]|^[[:space:]]*\[error\]|^[[:space:]]+(error:|> )|^> |^(fail|failed|--- fail)([[:space:]:]|$)|^traceback ' "$log" | tail -n 20 | cut -b 1-512 >&2 || true
      echo "Last lines of $log:" >&2
      tail -n 15 "$log" | cut -b 1-512 >&2
      echo "When these lines do not say why it failed, read $log instead of rerunning." >&2
    fi
  fi
  return "$status"
}
