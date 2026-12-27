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
claim_fd=

stale() {
  [ -e "$env_file" ] && [ ! -s "$env_file" ] &&
    [ -n "$(find "$env_file" -maxdepth 0 -mmin +1 -print -quit 2>/dev/null)" ]
}

warn_dev_shell() {
  printf 'playbook-agent-shell: the dev shell did not load; using the baseline shell. It will be retried after about a minute.\n' >&2
  { grep -v '^[[:space:]]*$' || true; } | tail -n 5 | cut -c 1-200 | sed 's/^/  /' >&2
}

load_dev_env() {
  if [ -n "${claim_fd-}" ]; then
    PATH=$agent_path nix print-dev-env --option warn-dirty false "$root" {claim_fd}>&- >"$1" 2>"$2"
  else
    PATH=$agent_path nix print-dev-env --option warn-dirty false "$root" >"$1" 2>"$2"
  fi
}

evaluate_env() {
  local tmp_file err_file mktemp_error cache_error created=0
  if ! mktemp_error=$(mktemp "$env_file.XXXXXX" 2>&1); then
    printf '%s\n' "$mktemp_error" | warn_dev_shell
    return 1
  fi
  tmp_file=$mktemp_error
  err_file=$tmp_file.err
  trap 'rm -f -- "$tmp_file" "$err_file"' EXIT
  if load_dev_env "$tmp_file" "$err_file"; then
    if cache_error=$(mv -f -- "$tmp_file" "$env_file" 2>&1); then
      rm -f -- "$tmp_file" "$err_file"
      trap - EXIT
      return 0
    fi
    rm -f -- "$tmp_file" "$err_file"
    trap - EXIT
    printf '%s\n' "$cache_error" | warn_dev_shell
    return 1
  fi
  : >"$tmp_file"
  if [ -e "$env_file" ]; then
    if [ ! -s "$env_file" ] && ! cache_error=$(touch -- "$env_file" 2>&1); then
      printf '%s\n' "$cache_error" | warn_dev_shell
    fi
  elif cache_error=$(ln "$tmp_file" "$env_file" 2>&1); then
    created=1
  elif [ ! -e "$env_file" ]; then
    printf '%s\n' "$cache_error" | warn_dev_shell
  fi
  if [ "$created" -eq 1 ] && [ ! -s "$env_file" ]; then
    warn_dev_shell <"$err_file"
  fi
  rm -f -- "$tmp_file" "$err_file"
  trap - EXIT
  return 1
}

if [ ! -e "$env_file" ]; then
  if mkdir_error=$(mkdir -p "$cache" 2>&1); then
    evaluate_env || true
    find "$cache" -maxdepth 1 \( -name '*.sh' -o -name '*.sh.*' \) -type f -mmin +1440 -delete 2>/dev/null || true
  else
    printf '%s\n' "$mkdir_error" | warn_dev_shell
  fi
elif stale; then
  if { exec {claim_fd}<"$env_file"; } 2>/dev/null; then
    flock_status=0
    flock_error=$(flock -n "$claim_fd" 2>&1) || flock_status=$?
    if [ "$flock_status" -ne 0 ]; then
      if [ "$flock_status" -ne 1 ]; then
        printf '%s\n' "$flock_error" | warn_dev_shell
      fi
    elif stale; then
      if touch_error=$(touch -- "$env_file" 2>&1); then
        evaluate_env || true
        find "$cache" -maxdepth 1 \( -name '*.sh' -o -name '*.sh.*' \) -type f -mmin +1440 -delete 2>/dev/null || true
      else
        printf '%s\n' "$touch_error" | warn_dev_shell
      fi
    fi
    exec {claim_fd}<&-
    claim_fd=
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
