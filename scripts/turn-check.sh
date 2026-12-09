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

notice() {
  gap
  printf '%s\n' "$1"
}

capped() {
  awk -v max="$1" -v rest="$2" 'NR <= max { print } END { if (NR > max) printf rest "\n", NR - max }'
}

if ! report=$(playbook-lint 2>&1); then
  section "playbook-lint found problems; each message says what to write instead:"
  printf '%s\n' "$report" | capped 400 "... %d more lines; run playbook-lint to see them all."
fi

while IFS= read -r file; do
  ready=$(integration_field "$file" ready)
  [ -n "$ready" ] && [ -e "$ready" ] || continue
  mapfile -t args < <(integration_args "$file" check)
  [ "${#args[@]}" -gt 0 ] || continue
  program=$(integration_field "$file" program)
  if ! command -v "$program" >/dev/null 2>&1; then
    section "The $(integration_field "$file" id) integration's program $program was not found; add its package to the dev shell:"
    printf '%s\n' "$program"
    continue
  fi
  if ! report=$("$program" "${args[@]}" 2>&1); then
    section "The $(integration_field "$file" id) integration's $program ${args[*]} found problems in $ready; fix each one with its skill:"
    printf '%s\n' "$report"
  fi
done < <(integration_files)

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

check_roots() {
  local base baseref hosts host key base_json state work fresh lost
  base=$(upstream_base) || return 0
  [ -n "$(git diff "$base" --name-only -- '*.nix' flake.lock)" ] || return 0
  hosts=$(flake_hosts "$root")
  [ -n "$hosts" ] || return 0

  baseref="git+file://$root?rev=$base"
  state=${XDG_STATE_HOME:-$HOME/.local/state}/playbook/roots/$(printf '%s' "$root" | sha256sum | cut -c1-16)
  mkdir -p "$state"
  work=$(mktemp -d)

  while IFS= read -r host; do
    key=$(printf '%s' "$host" | sha256sum | cut -c1-16)
    { host_roots "$root" "$host" >"$work/$key.json" 2>/dev/null || rm -f "$work/$key.json"; } &
    if [ ! -e "$state/$base-$key.json" ]; then
      {
        if host_roots "$baseref" "$host" >"$state/$base-$key.tmp" 2>/dev/null; then
          mv "$state/$base-$key.tmp" "$state/$base-$key.json"
        else
          rm -f "$state/$base-$key.tmp"
        fi
      } &
    fi
  done <<<"$hosts"
  wait

  printf '{"roots":0,"unserved":[],"lost":[],"names":[]}' >"$work/empty.json"
  while IFS= read -r host; do
    key=$(printf '%s' "$host" | sha256sum | cut -c1-16)
    [ -s "$work/$key.json" ] || continue
    base_json="$state/$base-$key.json"
    [ -s "$base_json" ] || base_json="$work/empty.json"
    comm -13 <(all_roots <"$base_json" | sort -u) <(all_roots <"$work/$key.json" | sort -u) >"$work/$key.added" || true
    if [ -s "$work/$key.added" ]; then
      awk -F '\t' -v host="$host" 'FILENAME == ARGV[1] { added[$1] = 1; next } ($1 in added) { printf "  %s: %s (%s)\n", host, $1, $2 }' \
        "$work/$key.added" <(unserved_roots <"$work/$key.json") >>"$work/fresh"
    fi
    awk -F '\t' -v host="$host" 'FILENAME == ARGV[1] { seen[$0] = 1; next } !($0 in seen) { printf "  %s: `%s` named %s\n", host, $1, $2 }' \
      <(lost_needs <"$base_json") <(lost_needs <"$work/$key.json") >>"$work/lost"
  done <<<"$hosts"
  fresh=$(cat "$work/fresh" 2>/dev/null || true)
  lost=$(cat "$work/lost" 2>/dev/null || true)
  rm -rf "$work"

  if [ -n "$fresh" ]; then
    notice "Roots this change adds that no need explains. Nothing in the project uses them, so their reason lives outside the code. Where someone relies on one and the reason is not obvious, declare the need in playbook.needs beside the code that serves it; otherwise leave it:"
    printf '%s\n' "$fresh"
  fi
  if [ -n "$lost" ]; then
    notice "Needs that now name a root the host does not have. Name what serves each one now in its servedBy, or delete the need if nobody relies on it anymore:"
    printf '%s\n' "$lost"
  fi
}

if [ -f flake.nix ]; then
  check_evaluations
  check_roots
fi
exit "$status"
