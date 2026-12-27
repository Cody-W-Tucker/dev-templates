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

stale() {
  [ -e "$env_file" ] && [ ! -s "$env_file" ] &&
    [ -n "$(find "$env_file" -maxdepth 0 -mmin +0 -print -quit 2>/dev/null)" ]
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
  trap 'rm -f -- "$tmp_file" "$err_file"; if [ -n "$claim_dir" ]; then rmdir -- "$claim_dir" 2>/dev/null || true; fi' EXIT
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
  find "$cache" -maxdepth 1 \( -name '*.sh' -o -name '*.sh.*' \) -mmin +1440 -delete 2>/dev/null || true
elif stale; then
  if mkdir -- "$env_file.retry" 2>/dev/null || {
    find "$env_file.retry" -maxdepth 0 -mmin +9 -delete 2>/dev/null || true
    mkdir -- "$env_file.retry" 2>/dev/null
  }; then
    claim_dir=$env_file.retry
    if stale; then
      evaluate_env || true
    fi
    rmdir -- "$claim_dir" 2>/dev/null || true
    claim_dir=
    find "$cache" -maxdepth 1 \( -name '*.sh' -o -name '*.sh.*' \) -mmin +1440 -delete 2>/dev/null || true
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
