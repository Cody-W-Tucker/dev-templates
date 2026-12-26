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

if [ -f flake.nix ] && [ "${PLAYBOOK_TURN_NIX_CHANGED-}" != 0 ]; then
  mapfile -d '' files < <(git ls-files -z --others --exclude-standard -- '*.nix' 2>/dev/null || true)
  if [ "${#files[@]}" -gt 0 ]; then
    section "New .nix files git does not track, so no evaluation can see them. git add the ones that belong to the project, and delete or ignore the rest:"
    printf '%s\n' "${files[@]}" | sed 's/^/  /' | capped 40 "  ... and %d more; git status lists them all."
  fi
fi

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

format_changed() {
  if [ -n "${PLAYBOOK_TURN_FORMATTER+set}" ] && [ -z "$PLAYBOOK_TURN_FORMATTER" ]; then
    return 0
  fi
  local files err formatted file base=HEAD
  git rev-parse --verify -q HEAD >/dev/null 2>&1 || base=4b825dc642cb6eb9a060e54bf8d69288fbee4904
  local -a existing=()
  local -A before=()
  mapfile -d '' files < <({
    git diff -z --name-only --diff-filter=d "$base" 2>/dev/null || true
    git ls-files -z --others --exclude-standard 2>/dev/null || true
  } | sort -zu)
  for file in "${files[@]}"; do
    if [ -f "$file" ] && [ ! -L "$file" ]; then
      existing+=("$file")
    fi
  done
  files=("${existing[@]}")
  [ "${#files[@]}" -gt 0 ] || return 0
  for file in "${files[@]}"; do
    before["$file"]=$(sha256sum -- "$file" | cut -d' ' -f1)
  done
  local -a formatter
  local formatter_label
  if [ -n "${PLAYBOOK_TURN_FORMATTER+set}" ]; then
    formatter=(env "PRJ_ROOT=$root" "$PLAYBOOK_TURN_FORMATTER")
    formatter_label=${PLAYBOOK_TURN_FORMATTER##*/}
  else
    formatter=(nix fmt --option warn-dirty false --)
    formatter_label="nix fmt"
  fi
  err=$(mktemp)
  if ! "${formatter[@]}" "${files[@]}" >/dev/null 2>"$err"; then
    if ! grep -q "does not provide attribute" "$err"; then
      section "The project's formatter ($formatter_label) failed on the changed files:"
      clean <"$err" | tail -n 20 | sed 's/^/  /'
    fi
    rm -f "$err"
    return 0
  fi
  rm -f "$err"
  formatted=""
  for file in "${files[@]}"; do
    [ "$(sha256sum -- "$file" | cut -d' ' -f1)" != "${before[$file]}" ] || continue
    formatted+="$file"$'\n'
  done
  if [ -n "$formatted" ]; then
    gap
    echo "Formatted with the project's formatter ($formatter_label):"
    printf '%s' "$formatted" | sed 's/^/  /' | capped 40 "  ... and %d more."
  fi
}

evaluate() {
  if [ -n "${PLAYBOOK_IETS-}" ] && "$PLAYBOOK_IETS" eval --raw "$root#$1" >/dev/null 2>&1; then
    return 0
  fi
  nix eval --option warn-dirty false --raw "$root#$1" >/dev/null
}

check_hosts() {
  local hosts host work key
  work=$(mktemp -d)
  if ! nix eval --option warn-dirty false --json "$root#nixosConfigurations" --apply builtins.attrNames >"$work/hosts" 2>"$work/hosts.err"; then
    if ! grep -q "does not provide attribute" "$work/hosts.err"; then
      section "The flake's nixosConfigurations no longer evaluate:"
      clean <"$work/hosts.err" | last_error | sed 's/^/  /'
    fi
    rm -rf "$work"
    return 0
  fi
  hosts=$(jq -r '.[]' "$work/hosts")
  if [ -z "$hosts" ]; then
    rm -rf "$work"
    return 0
  fi

  while IFS= read -r host; do
    key=$(printf '%s' "$host" | sha256sum | cut -c1-16)
    { evaluate "nixosConfigurations.\"$host\".config.system.build.toplevel.drvPath" 2>"$work/$key.err" || touch "$work/$key.failed"; } &
  done <<<"$hosts"
  wait

  while IFS= read -r host; do
    key=$(printf '%s' "$host" | sha256sum | cut -c1-16)
    [ -e "$work/$key.failed" ] || continue
    section "$host no longer evaluates:"
    clean <"$work/$key.err" | last_error | sed 's/^/  /'
  done <<<"$hosts"
  rm -rf "$work"
}

if [ -f flake.nix ]; then
  format_changed
  if [ "${PLAYBOOK_TURN_NIX_CHANGED-}" != 0 ]; then
    check_hosts
  fi
fi
exit "$status"
