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
    if ! grep -aiEm 8 'error|fail|panic|exception|fatal' "$log" | cut -b 1-512 >&2; then
      tail -c 4096 "$log" >&2
    fi
  fi
  return "$status"
}
