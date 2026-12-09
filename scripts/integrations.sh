usage() {
  echo "Usage: playbook-integrations [list | json | check]" >&2
  exit 2
}

command=${1:-list}
[ "$#" -le 1 ] || usage

shopt -s nullglob
files=("$PLAYBOOK_INTEGRATIONS"/*.json)

all() {
  if [ "${#files[@]}" -eq 0 ]; then
    echo '[]'
  else
    for file in "${files[@]}"; do
      jq empty "$file" >/dev/null 2>&1 || { echo "integrations/$(basename "$file") is not valid JSON" >&2; return 1; }
    done
    jq -s 'sort_by(.id)' "${files[@]}"
  fi
}

case "$command" in
  json)
    all
    ;;
  list)
    all | jq -r '
      ["id", "status", "package", "reviewed"],
      (.[] | [.id, .status, .package, .reviewed])
      | @tsv' | column -t -s "$(printf '\t')"
    ;;
  check)
    status=0
    for file in "${files[@]}"; do
      name=$(basename "$file" .json)
      if ! jq empty "$file" >/dev/null 2>&1; then
        printf 'integrations/%s.json is not valid JSON\n' "$name"
        status=1
        continue
      fi
      problems=$(jq -r --arg name "$name" '
        def need(k): if (has(k) and (.[k] | tostring | length > 0)) then empty else "is missing \(k)" end;
        need("id"), need("status"), need("serves"), need("holds"), need("offer"), need("applies"),
        need("package"), need("program"), need("setup"), need("settle_when"), need("retire_when"),
        need("origin"), need("reviewed"),
        (if .id != $name then "has id \(.id) but the file is \($name).json" else empty end),
        (if (.status | IN("trial", "settled", "retired")) then empty
         else "has status \(.status); use trial, settled or retired" end),
        (if (.applies | type) == "object" and (.applies.file | type) == "string" and (.applies.jq | type) == "string"
         then empty else "needs applies.file and applies.jq, the file whose contents decide whether a project is offered it" end),
        (if ((.check // []) | type) == "array" and ((.usage // []) | type) == "array" then empty
         else "lists check and usage as arrays of arguments to its program" end),
        (if has("check") and ((.ready // "") == "") then "has a check but no ready path saying when to run it" else empty end)
      ' "$file")
      if expr=$(jq -r '.applies.jq // empty' "$file") && [ -n "$expr" ] && ! jq "$expr" <<<'{}' >/dev/null 2>&1; then
        problems+=$'\n'"has an applies.jq that jq cannot run"
      fi
      while IFS= read -r problem; do
        [ -n "$problem" ] || continue
        printf 'integrations/%s.json %s\n' "$name" "$problem"
        status=1
      done <<<"$problems"
    done
    exit "$status"
    ;;
  *) usage ;;
esac
