root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
cd "$root"
status=0
printed=0

gap() {
  [ "$printed" -eq 0 ] || echo
  printed=1
}

section() {
  gap
  status=1
  printf '%s\n' "$1"
}

capped() {
  awk -v max="$1" -v rest="$2" 'NR <= max { print } END { if (NR > max) printf rest "\n", NR - max }'
}

if [ -f flake.nix ]; then
  files=$(git ls-files --others --exclude-standard 2>/dev/null || true)
  if [ -n "$files" ]; then
    section "New files git does not track, so the flake cannot see them. git add the ones that belong to the project, and delete or ignore the rest:"
    printf '%s\n' "$files" | sed 's/^/  /' | capped 40 "  ... and %d more; git status lists them all."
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

evaluate() {
  local err
  if [ -n "${PLAYBOOK_IETS-}" ] && err=$("$PLAYBOOK_IETS" eval --no-tracing-cache --raw "$1#$2" 2>&1 >/dev/null); then
    [ -z "$err" ] || printf '%s\n' "$err" >&2
    return 0
  fi
  nix eval --option warn-dirty false --raw "$1#$2" >/dev/null
}

targets() {
  local system
  nix eval --option warn-dirty false --json "$root#nixosConfigurations" --apply builtins.attrNames 2>/dev/null |
    jq -r '.[] | "\(.)\tnixosConfigurations.\"\(.)\".config.system.build.toplevel.drvPath"' || true
  system=$(nix eval --raw --impure --expr builtins.currentSystem 2>/dev/null) || return 0
  if [ "$(nix eval --option warn-dirty false --json "$root#checks.$system" --apply 'c: c ? workarounds' 2>/dev/null)" = true ]; then
    printf 'the workarounds check\tchecks.%s.workarounds.drvPath\n' "$system"
  fi
}

check_evaluations() {
  local base baseref list label attr key state work baseline fresh
  base=$(upstream_base) || return 0
  [ -n "$(git diff "$base" --name-only -- '*.nix' flake.lock)" ] || return 0
  list=$(targets)
  [ -n "$list" ] || return 0

  baseref="git+file://$root?rev=$base"
  state=${XDG_STATE_HOME:-$HOME/.local/state}/playbook/hosts/$(printf '%s' "$root" | sha256sum | cut -c1-16)
  mkdir -p "$state"
  work=$(mktemp -d)

  while IFS=$'\t' read -r label attr; do
    key=$(printf '%s' "$attr" | sha256sum | cut -c1-16)
    { evaluate "$root" "$attr" 2>"$work/$key.err" || touch "$work/$key.failed"; } &
    if [ ! -e "$state/warnings-$base-$key" ]; then
      { evaluate "$baseref" "$attr" 2>&1 | clean | warnings >"$state/warnings-$base-$key.tmp" &&
        mv "$state/warnings-$base-$key.tmp" "$state/warnings-$base-$key"; } &
    fi
  done <<<"$list"
  wait

  while IFS=$'\t' read -r label attr; do
    key=$(printf '%s' "$attr" | sha256sum | cut -c1-16)
    if [ -e "$work/$key.failed" ]; then
      section "$label no longer evaluates:"
      clean <"$work/$key.err" | last_error | sed 's/^/  /'
      continue
    fi
    baseline=$state/warnings-$base-$key
    [ -e "$baseline" ] || baseline=/dev/null
    fresh=$(clean <"$work/$key.err" | warnings | comm -13 "$baseline" -)
    if [ -n "$fresh" ]; then
      section "New evaluation warnings on $label since $(git rev-parse --short "$base"):"
      printf '%s\n' "$fresh" | sed 's/^/  /'
    fi
  done <<<"$list"
  rm -rf "$work"
}

if [ -f flake.nix ]; then
  check_evaluations
fi
exit "$status"
