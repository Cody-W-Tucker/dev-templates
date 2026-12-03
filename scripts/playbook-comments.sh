usage() {
  echo "Usage: playbook-comments inventory [PATH ...] | show LEDGER | verify LEDGER" >&2
  exit 2
}

outcomes='["deleted", "code", "mechanism", "decision", "fixed", "recorded"]'

[ "$#" -ge 1 ] || usage
command=$1
shift

case "$command" in
  inventory)
    if [ "$#" -eq 0 ]; then
      set -- .
    fi
    { ast-grep scan --config "$(playbook_sgconfig)" --json=stream "$@" 2>/dev/null || true; } |
      jq -s '
        sort_by(.file, .range.start.line)
        | to_entries
        | map({
            id: "c\(.key + 1)",
            file: .value.file,
            line: (.value.range.start.line + 1),
            text: .value.text,
            outcome: null,
            where: null
          })'
    ;;
  show)
    [ "$#" -eq 1 ] || usage
    jq -r '
      ["id", "where in code", "outcome", "where it went", "comment"],
      (.[] | [.id, "\(.file):\(.line)", (.outcome // "-"), (.where // "-"), (.text | split("\n")[0])])
      | @tsv' "$1" | column -t -s "$(printf '\t')"
    ;;
  verify)
    [ "$#" -eq 1 ] || usage
    problems=$(jq -r --argjson outcomes "$outcomes" '
      .[]
      | if .outcome == null then "\(.id) \(.file):\(.line) has no outcome; every comment is accounted for"
        elif (.outcome | IN($outcomes[])) | not then "\(.id) has outcome \(.outcome); use one of \($outcomes | join(", "))"
        elif (.outcome | IN("mechanism", "decision", "recorded")) and ((.where // "") == "") then "\(.id) is \(.outcome) but says nowhere where it went, so a reviewer cannot follow it"
        else empty end' "$1")
    if [ -n "$problems" ]; then
      printf '%s\n' "$problems" >&2
      exit 1
    fi
    jq -r 'group_by(.outcome) | map("\(.[0].outcome): \(length)") | join(", ")' "$1"
    ;;
  *) usage ;;
esac
