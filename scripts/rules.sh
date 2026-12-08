usage() {
  cat >&2 <<'EOF'
Usage: playbook-rules COMMAND

  status [--tsv]       how each rule in checks/rules compares with the locked playbook
  diff ID              the playbook's version of a rule against this project's
  init LANGUAGE ...    seed a new project with these languages and write checks/sgconfig.yml;
                       a framework's rules, such as nextjs, come only when it is named;
                       once that file exists it does nothing, so add rules with add
  add [ID|GROUP ...]   copy playbook rules and their tests in; a group such as nextjs
                       brings that framework's rules for this project's languages; with
                       no argument, every rule for a language in this project, and for
                       a framework it already carries rules for, that is not here yet
  take ID              replace this project's copy with the playbook's
  keep ID              record that this project's copy is reconciled with the playbook's
  export DIR           copy the locked playbook's rules and tests into DIR
  update --since DIR   what changed upstream since the rules exported to DIR
EOF
  exit 2
}

if ! root=$(git rev-parse --show-toplevel 2>/dev/null); then
  if [ "${1:-}" = init ]; then
    echo "playbook-rules: not in a Git repository, so the playbook's rules were not copied in." >&2
    exit 0
  fi
  echo "playbook-rules: run it inside the project's Git repository." >&2
  exit 2
fi
cd "$root"

local_rules=checks/rules
local_tests=checks/tests
local_config=checks/sgconfig.yml

if [ "${1:-}" = init ] && [ -f "$local_config" ]; then
  exit 0
fi

declare -A upstream
declare -A here
while read -r file; do
  [ -n "$file" ] && upstream[$(rule_id "$file")]=$file
done < <(rule_files "$PLAYBOOK_RULES")
while read -r file; do
  [ -n "$file" ] && here[$(rule_id "$file")]=$file
done < <(rule_files "$local_rules")

project_wanted() {
  { project_languages; local_rule_groups; } | sort -u | tr '\n' ' '
}

need_upstream() {
  if [ -z "${upstream[$1]:-}" ]; then
    echo "playbook-rules: the locked playbook has no rule $1." >&2
    exit 1
  fi
}

need_here() {
  if [ -z "${here[$1]:-}" ]; then
    echo "playbook-rules: checks/rules has no rule $1." >&2
    exit 1
  fi
}

upstream_test() {
  rule_test_path "$PLAYBOOK_RULES" "$PLAYBOOK_TESTS" "${upstream[$1]}"
}

local_test() {
  local found
  found=$(rule_test_of "$local_tests" "$1")
  if [ -n "$found" ]; then
    echo "$found"
  else
    rule_test_path "$local_rules" "$local_tests" "${here[$1]}"
  fi
}

copy_in() {
  local id=$1 target=$2 test_target=$3 source_test
  source_test=$(upstream_test "$id")
  mkdir -p "$(dirname "$target")"
  cp "${upstream[$id]}" "$target"
  chmod u+w "$target"
  rule_stamp "$target" "$(rule_hash "${upstream[$id]}")" "$(file_hash "$source_test")"
  if [ -f "$source_test" ]; then
    mkdir -p "$(dirname "$test_target")"
    cp "$source_test" "$test_target"
    chmod u+w "$test_target"
  else
    rm -f "$test_target"
  fi
}

state_of() {
  local id=$1 file recorded recorded_tests changed=no local_changed=no
  file=${here[$id]:-}
  if [ -z "$file" ]; then
    echo missing
    return
  fi
  recorded=$(rule_meta "$file" playbook)
  if [ -z "$recorded" ] || [ -z "${upstream[$id]:-}" ]; then
    echo own
    return
  fi
  if [ "$recorded" != "$(rule_hash "${upstream[$id]}")" ]; then
    changed=yes
  fi
  recorded_tests=$(rule_meta "$file" playbook-tests)
  if [ -n "$recorded_tests" ]; then
    [ "$recorded_tests" = "$(file_hash "$(upstream_test "$id")")" ] || changed=yes
    [ "$recorded_tests" = "$(file_hash "$(local_test "$id")")" ] || local_changed=yes
  elif [ "$(file_hash "$(local_test "$id")")" != "$(file_hash "$(upstream_test "$id")")" ]; then
    changed=yes
    local_changed=yes
  fi
  if [ "$(rule_hash "$file")" != "$recorded" ]; then
    local_changed=yes
  fi
  if [ -n "$(rule_meta "$file" disabled)" ]; then
    if [ "$changed" = yes ]; then echo disabled-behind; else echo disabled; fi
  elif [ "$local_changed" = yes ]; then
    if [ "$changed" = yes ]; then echo diverged; else echo modified; fi
  elif [ "$changed" = yes ]; then
    echo behind
  else
    echo same
  fi
}

describe() {
  case "$1" in
    same) echo "matches the playbook" ;;
    modified) echo "changed here; offer it home if it would help every project" ;;
    behind) echo "the playbook changed it since this copy; take it or keep this one" ;;
    diverged) echo "changed here and in the playbook; merge, then keep" ;;
    disabled) echo "off here: $(rule_meta "${here[$2]}" disabled)" ;;
    disabled-behind) echo "off here, and the playbook changed it; review the reason, then keep" ;;
    own) echo "this project's own rule" ;;
    missing) echo "a playbook rule for a language here that this project does not carry" ;;
  esac
}

status() {
  local tsv=$1 id wanted state
  wanted=" $(project_wanted) "
  {
    for id in "${!here[@]}"; do
      state=$(state_of "$id")
      printf '%s\t%s\t%s\t%s\n' "$state" "$id" "${here[$id]}" "$(describe "$state" "$id")"
    done
    for id in "${!upstream[@]}"; do
      [ -z "${here[$id]:-}" ] || continue
      rule_wanted "${upstream[$id]}" "$PLAYBOOK_RULES" "$wanted" || continue
      printf 'missing\t%s\t%s\t%s\n' "$id" "-" "$(describe missing "$id")"
    done
  } | sort -t "$(printf '\t')" -k2,2 | if [ "$tsv" = true ]; then cat; else column -t -s "$(printf '\t')"; fi
}

show_diff() {
  local id=$1 test_here upstream_side
  need_upstream "$id"
  need_here "$id"
  diff -u --label "playbook/${upstream[$id]#"$PLAYBOOK_RULES"/}" --label "${here[$id]}" "${upstream[$id]}" "${here[$id]}" || true
  test_here=$(local_test "$id")
  upstream_side=$(upstream_test "$id")
  [ -f "$upstream_side" ] || upstream_side=/dev/null
  [ -f "$test_here" ] || test_here=/dev/null
  if [ "$upstream_side" != /dev/null ] || [ "$test_here" != /dev/null ]; then
    diff -u --label "playbook tests" --label "$test_here" "$upstream_side" "$test_here" || true
  fi
}

rules_for() {
  local wanted=" $* " id
  for id in "${!upstream[@]}"; do
    [ -z "${here[$id]:-}" ] || continue
    rule_wanted "${upstream[$id]}" "$PLAYBOOK_RULES" "$wanted" || continue
    echo "$id"
  done | sort
}

group_rules() {
  local wanted id
  wanted=" $(project_languages | tr '\n' ' ') $1 "
  for id in $(rules_for "$wanted"); do
    [ "$(rule_group "$PLAYBOOK_RULES" "${upstream[$id]}")" = "$1" ] && echo "$id"
  done
}

add() {
  local id target
  for id in "$@"; do
    need_upstream "$id"
    if [ -n "${here[$id]:-}" ]; then
      echo "playbook-rules: $id is already in ${here[$id]}; use diff, take or keep." >&2
      exit 1
    fi
    target="$local_rules/${upstream[$id]#"$PLAYBOOK_RULES"/}"
    copy_in "$id" "$target" "$(rule_test_path "$local_rules" "$local_tests" "$target")"
    echo "added $target"
  done
  if [ ! -f "$local_config" ]; then
    install -Dm644 "$PLAYBOOK_PROJECT_SGCONFIG" "$local_config"
  fi
}

take() {
  local id=$1
  need_upstream "$id"
  need_here "$id"
  copy_in "$id" "${here[$id]}" "$(local_test "$id")"
  echo "took the playbook's $id into ${here[$id]}"
}

keep() {
  local id=$1 file hash
  need_upstream "$id"
  need_here "$id"
  file=${here[$id]}
  if [ -z "$(rule_meta "$file" playbook)" ]; then
    echo "playbook-rules: $file has no metadata.playbook, so it is this project's own rule and has nothing to reconcile." >&2
    exit 1
  fi
  hash=$(rule_hash "${upstream[$id]}")
  rule_stamp "$file" "$hash" "$(file_hash "$(upstream_test "$id")")"
  echo "recorded $file as reconciled with the playbook's $id ($hash)"
}

export_to() {
  local dir=$1
  mkdir -p "$dir"
  rm -rf "$dir/rules" "$dir/tests"
  cp -r "$PLAYBOOK_RULES" "$dir/rules"
  if [ -d "$PLAYBOOK_TESTS" ]; then
    cp -r "$PLAYBOOK_TESTS" "$dir/tests"
  fi
  chmod -R u+w "$dir"
  echo "exported the locked playbook's rules to $dir"
}

update() {
  local since=$1 id file state wanted advice previous previous_test now_test offers=0
  declare -A before
  if [ ! -d "$since/rules" ]; then
    echo "playbook-rules: $since has no rules; run playbook-rules export $since before moving the lock." >&2
    exit 2
  fi
  while read -r file; do
    [ -n "$file" ] && before[$(rule_id "$file")]=$file
  done < <(rule_files "$since/rules")
  wanted=" $(project_wanted) "

  for id in $(printf '%s\n' "${!upstream[@]}" | sort); do
    previous=${before[$id]:-/dev/null}
    previous_test=$(rule_test_path "$since/rules" "$since/tests" "$previous")
    [ -n "${before[$id]:-}" ] || previous_test=/dev/null
    if [ "$(rule_hash "$previous")" = "$(rule_hash "${upstream[$id]}")" ] && [ "$(file_hash "$previous_test")" = "$(file_hash "$(upstream_test "$id")")" ]; then
      continue
    fi
    state=$(state_of "$id")
    case "$state" in
      same | own | modified | disabled) continue ;;
      missing)
        rule_wanted "${upstream[$id]}" "$PLAYBOOK_RULES" "$wanted" || continue
        advice="no local copy. Offer: playbook-rules add $id, or leave it out."
        ;;
      behind) advice="local copy unchanged. Offer: playbook-rules take $id, or keep $id." ;;
      diverged) advice="local copy also changed. Offer a merge, then playbook-rules keep $id." ;;
      disabled-behind) advice="off here: $(rule_meta "${here[$id]}" disabled). Offer to review the reason, then keep $id." ;;
    esac
    printf '\n== %s: %s\n' "$id" "$advice"
    diff -u --label before --label now "$previous" "${upstream[$id]}" || true
    now_test=$(upstream_test "$id")
    [ -f "$previous_test" ] || previous_test=/dev/null
    [ -f "$now_test" ] || now_test=/dev/null
    if [ "$previous_test" != /dev/null ] || [ "$now_test" != /dev/null ]; then
      diff -u --label before-tests --label now-tests "$previous_test" "$now_test" || true
    fi
    if [ "$state" = diverged ]; then
      show_diff "$id"
    fi
    offers=$((offers + 1))
  done

  for id in $(printf '%s\n' "${!before[@]}" | sort); do
    [ -z "${upstream[$id]:-}" ] || continue
    [ -n "${here[$id]:-}" ] || continue
    if [ "$(rule_hash "${here[$id]}")" = "$(rule_meta "${here[$id]}" playbook)" ] && { [ -z "$(rule_meta "${here[$id]}" playbook-tests)" ] || [ "$(file_hash "$(local_test "$id")")" = "$(rule_meta "${here[$id]}" playbook-tests)" ]; }; then
      printf '\n== %s: the playbook retired it and this copy is unchanged. Offer to delete %s and its tests.\n' "$id" "${here[$id]}"
    else
      printf '\n== %s: the playbook retired it, and this project changed its copy. Offer to keep it as its own rule by removing metadata.playbook, or delete it.\n' "$id"
    fi
    offers=$((offers + 1))
  done

  if [ "$offers" -eq 0 ]; then
    echo "No rule this project carries changed in the playbook; nothing to offer."
  else
    printf '\n%s rule change(s) to offer. Rules the playbook did not change are left as they are.\n' "$offers"
  fi
}

[ "$#" -ge 1 ] || usage
command=$1
shift
case "$command" in
  status)
    tsv=false
    if [ "${1:-}" = --tsv ]; then
      tsv=true
    fi
    status "$tsv"
    ;;
  diff)
    [ "$#" -eq 1 ] || usage
    show_diff "$1"
    ;;
  add)
    if [ "$#" -eq 0 ]; then
      mapfile -t ids < <(rules_for "$(project_wanted)") || true
    else
      ids=()
      for name in "$@"; do
        if [ -z "${upstream[$name]:-}" ] && [ -d "$PLAYBOOK_RULES/$name" ]; then
          mapfile -t -O "${#ids[@]}" ids < <(group_rules "$name") || true
        else
          ids+=("$name")
        fi
      done
    fi
    add "${ids[@]}"
    ;;
  init)
    [ "$#" -ge 1 ] || usage
    mapfile -t ids < <(rules_for "$@") || true
    if [ "${#ids[@]}" -gt 0 ]; then
      add "${ids[@]}"
    elif [ ! -f "$local_config" ]; then
      install -Dm644 "$PLAYBOOK_PROJECT_SGCONFIG" "$local_config"
    fi
    ;;
  take)
    [ "$#" -eq 1 ] || usage
    take "$1"
    ;;
  keep)
    [ "$#" -eq 1 ] || usage
    keep "$1"
    ;;
  export)
    [ "$#" -eq 1 ] || usage
    export_to "$1"
    ;;
  update)
    [ "$#" -eq 2 ] && [ "$1" = --since ] || usage
    update "$2"
    ;;
  *) usage ;;
esac
