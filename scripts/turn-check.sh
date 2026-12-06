root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
cd "$root"
status=0

section() {
  [ "$status" -eq 0 ] || echo
  status=1
  printf '%s\n' "$1"
}

if ! report=$(playbook-lint 2>&1); then
  section "playbook-lint found problems; each message says what to write instead:"
  printf '%s\n' "$report"
fi

if [ -f flake.nix ]; then
  files=$(git ls-files --others --exclude-standard 2>/dev/null || true)
  if [ -n "$files" ]; then
    section "New files git does not track, so the flake cannot see them. git add the ones that belong to the project, and delete or ignore the rest:"
    while IFS= read -r file; do
      printf '  %s\n' "$file"
    done <<<"$files"
  fi
fi

upstream_base() {
  local branch
  branch=$(git symbolic-ref -q --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
  git merge-base HEAD "$branch" 2>/dev/null || git rev-parse -q --verify HEAD 2>/dev/null
}

clean() {
  sed -E -e 's/\x1b\[[0-9;]*m//g' -e 's#/nix/store/[a-z0-9]{32}-source/##g'
}

last_error() {
  awk '
    /^[[:space:]]*error:/ { block = ""; match($0, /^[[:space:]]*/); depth = RLENGTH }
    { line = $0; sub("^ {0," depth "}", "", line); block = block line "\n" }
    END { printf "%s", block }
  ' | sed -n '1,40p'
}

warnings() {
  grep -E '^(evaluation )?warning:' | grep -v 'Git tree .* is dirty' | sort -u || true
}

evaluate_host() {
  nix eval --option warn-dirty false --raw "$1#nixosConfigurations.\"$2\".config.system.build.toplevel.drvPath" >/dev/null
}

check_hosts() {
  local base baseref hosts host state work baseline fresh
  base=$(upstream_base) || return 0
  [ -n "$(git diff "$base" --name-only -- '*.nix' flake.lock)" ] || return 0
  hosts=$(nix eval --option warn-dirty false --json "$root#nixosConfigurations" --apply builtins.attrNames 2>/dev/null | jq -r '.[]') || return 0
  [ -n "$hosts" ] || return 0

  baseref="git+file://$root?rev=$base"
  state=${XDG_STATE_HOME:-$HOME/.local/state}/playbook/hosts/$(printf '%s' "$root" | sha256sum | cut -c1-16)
  mkdir -p "$state"
  work=$(mktemp -d)

  for host in $hosts; do
    { evaluate_host "$root" "$host" 2>"$work/$host.err" || touch "$work/$host.failed"; } &
    if [ ! -e "$state/warnings-$base-$host" ]; then
      { evaluate_host "$baseref" "$host" 2>&1 | clean | warnings >"$state/warnings-$base-$host.tmp" &&
        mv "$state/warnings-$base-$host.tmp" "$state/warnings-$base-$host"; } &
    fi
  done
  wait

  for host in $hosts; do
    if [ -e "$work/$host.failed" ]; then
      section "$host no longer evaluates:"
      clean <"$work/$host.err" | last_error | sed 's/^/  /'
      continue
    fi
    baseline=$state/warnings-$base-$host
    [ -e "$baseline" ] || baseline=/dev/null
    fresh=$(clean <"$work/$host.err" | warnings | comm -13 "$baseline" -)
    if [ -n "$fresh" ]; then
      section "New evaluation warnings on $host since $(git rev-parse --short "$base"):"
      printf '%s\n' "$fresh" | sed 's/^/  /'
    fi
  done
  rm -rf "$work"
}

if [ -f flake.nix ]; then
  check_hosts
fi
exit "$status"
