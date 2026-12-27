case "${1-}" in
  --version | --help) exec "$PLAYBOOK_BASH" "$@" ;;
esac

if [ -n "${DIRENV_DIFF-}" ] && [ -z "${PLAYBOOK_SHELL_UNLOADED-}" ]; then
  PLAYBOOK_SHELL_UNLOADED=1 exec "$PLAYBOOK_DIRENV" exec "$PLAYBOOK_STORE_DIR" "$0" "$@"
fi
unset PLAYBOOK_SHELL_UNLOADED

agent_path=$PLAYBOOK_RUNTIME${PATH:+:$PATH}
PATH=$PLAYBOOK_TOOLS${agent_path:+:$agent_path}

hand_over() {
  PATH=$agent_path
  exec "$@"
}

run() {
  hand_over "$PLAYBOOK_BASH" --noprofile --norc "$@"
}

root=$(git rev-parse --show-toplevel 2>/dev/null) || run "$@"
[ -f "$root/flake.nix" ] || run "$@"

cache=$(git -C "$root" rev-parse --path-format=absolute --git-common-dir)/playbook/dev-env
key=$(
  {
    printf '%s\n' "$root"
    git -C "$root" ls-files --stage -- '*.nix' flake.lock
    git -C "$root" diff -- '*.nix' flake.lock
  } | sha256sum | cut -c1-32
)
env_file=$cache/$key.sh
claim_dir=
claim_inode=

stale() {
  [ -e "$env_file" ] && [ ! -s "$env_file" ] &&
    [ -n "$(find "$env_file" -maxdepth 0 -mmin +0 -print -quit 2>/dev/null)" ]
}

proc_rest() {
  local s
  s=$(cat -- "/proc/$1/stat" 2>/dev/null || true)
  [ -n "$s" ] || return 1
  printf '%s\n' "${s##*) }"
}

claim_token() {
  local rest
  rest=$(proc_rest "$$") || rest=
  if [ -n "$rest" ]; then
    local -a f=()
    read -ra f <<< "$rest"
    if [ -n "${f[19]-}" ]; then
      printf '%s %s\n' "$$" "${f[19]}"
      return 0
    fi
  fi
  printf '%s\n' "$$"
}

holder_alive() {
  local pid=$1 start=${2-}
  case $pid in
    '' | *[!0-9]*) return 1 ;;
  esac
  if [ -n "$start" ]; then
    local rest
    rest=$(proc_rest "$pid") || return 1
    local -a f=()
    read -ra f <<< "$rest"
    case ${f[0]-} in
      Z | X | x) return 1 ;;
    esac
    [ "${f[19]-}" = "$start" ]
    return $?
  fi
  kill -0 "$pid" 2>/dev/null
}

write_claim_token() {
  printf '%s\n' "$(claim_token)" > "$env_file.retry/pid" 2>/dev/null || true
}

claim_still_mine() {
  [ -n "$claim_inode" ] &&
    [ "$(stat -c '%i' -- "$env_file.retry" 2>/dev/null || true)" = "$claim_inode" ] &&
    [ "$(cat -- "$env_file.retry/pid" 2>/dev/null || true)" = "$(claim_token)" ]
}

acquire_claim() {
  if mkdir -- "$env_file.retry" 2>/dev/null; then
    claim_inode=$(stat -c '%i' -- "$env_file.retry" 2>/dev/null || true)
    write_claim_token
    claim_still_mine || return 1
    return 0
  fi
  local captured pid start
  captured=$env_file.retry/pid.reclaim.$$
  if mv -- "$env_file.retry/pid" "$captured" 2>/dev/null; then
    read -r pid start <<< "$(cat -- "$captured" 2>/dev/null || true)"
    if holder_alive "$pid" "$start"; then
      mv -- "$captured" "$env_file.retry/pid" 2>/dev/null || true
      return 1
    fi
    case $pid in
      '' | *[!0-9]*)
        if [ -z "$(find "$env_file.retry" -maxdepth 0 -mmin +0 -print -quit 2>/dev/null)" ]; then
          mv -- "$captured" "$env_file.retry/pid" 2>/dev/null || true
          return 1
        fi
        ;;
    esac
    rm -f -- "$captured" 2>/dev/null || true
  else
    [ -n "$(find "$env_file.retry" -maxdepth 0 -mmin +0 -print -quit 2>/dev/null)" ] || return 1
  fi
  rmdir -- "$env_file.retry" 2>/dev/null || return 1
  mkdir -- "$env_file.retry" 2>/dev/null || return 1
  claim_inode=$(stat -c '%i' -- "$env_file.retry" 2>/dev/null || true)
  write_claim_token
  claim_still_mine || return 1
  return 0
}

release_claim() {
  [ -n "$claim_dir" ] || return 0
  claim_still_mine || return 0
  rm -f -- "$claim_dir/pid" 2>/dev/null || true
  rmdir -- "$claim_dir" 2>/dev/null || true
}

warn_failure() {
  local err_file=$1
  {
    printf 'playbook-agent-shell: the dev shell did not load; using the baseline shell. It will be retried after about a minute.\n'
    { grep -v '^[[:space:]]*$' -- "$err_file" 2>/dev/null || true; } | tail -n 5 | cut -c 1-200 | sed 's/^/  /'
  } >&2
}

evaluate_env() {
  local tmp_file err_file created=0
  tmp_file=$(mktemp "$env_file.XXXXXX")
  err_file=$tmp_file.err
  trap 'rm -f -- "$tmp_file" "$err_file"; release_claim' EXIT
  if PATH=$agent_path nix print-dev-env --option warn-dirty false "$root" >"$tmp_file" 2>"$err_file"; then
    mv -f -- "$tmp_file" "$env_file"
    rm -f -- "$tmp_file" "$err_file"
    trap - EXIT
    return 0
  fi
  : >"$tmp_file"
  if [ -e "$env_file" ]; then
    if [ ! -s "$env_file" ]; then
      touch -- "$env_file" 2>/dev/null || true
    fi
  elif ln "$tmp_file" "$env_file" 2>/dev/null; then
    created=1
  else
    [ -e "$env_file" ]
  fi
  if [ "$created" -eq 1 ] && [ ! -s "$env_file" ]; then
    warn_failure "$err_file"
  fi
  rm -f -- "$tmp_file" "$err_file"
  trap - EXIT
  return 1
}

if [ ! -e "$env_file" ]; then
  mkdir -p "$cache"
  evaluate_env || true
  find "$cache" -maxdepth 1 \( -name '*.sh' -o -name '*.sh.*' \) -type f -mmin +1440 -delete 2>/dev/null || true
elif stale; then
  if acquire_claim; then
    claim_dir=$env_file.retry
    if stale; then
      evaluate_env || true
    fi
    release_claim
    claim_dir=
    find "$cache" -maxdepth 1 \( -name '*.sh' -o -name '*.sh.*' \) -type f -mmin +1440 -delete 2>/dev/null || true
  fi
fi

[ -s "$env_file" ] || run "$@"

args=("$@")
set --
set +o errexit +o pipefail
for name in TMP TMPDIR TEMP TEMPDIR; do
  if [ -n "${!name+set}" ]; then
    printf -v "saved_$name" '%s' "${!name}"
  fi
done
PATH=$agent_path
# shellcheck source=/dev/null
. "$env_file" >&2
[ -z "${NIX_BUILD_TOP-}" ] || rm -rf -- "$NIX_BUILD_TOP"
unset NIX_BUILD_TOP
for name in TMP TMPDIR TEMP TEMPDIR; do
  saved=saved_$name
  if [ -n "${!saved+set}" ]; then
    export "$name=${!saved}"
  else
    unset "$name"
  fi
done
exec "$PLAYBOOK_BASH" --noprofile --norc "${args[@]}"
