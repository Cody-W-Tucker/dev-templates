status=0
read -ra skill_dirs <<<"$PLAYBOOK_SKILLS"
mapfile -d '' skill_files < <(find "${skill_dirs[@]}" -name '*.md' -print0)

check_agents_file() {
  local name=$1 file=$2 source copied label
  shift 2
  while IFS=$'\t' read -r line text; do
    echo "$name:$line gives a delivery step outside a \"When you start a change for the person:\" paragraph, so a pipeline step reading it cannot tell it is not for it: $text" >&2
    status=1
  done < <(delivery_lines "$file")
  for source in "$@"; do
    copied=$(shared_prose_matches "$source" "$file")
    if [ "${copied%%$'\t'*}" -gt 0 ]; then
      label=starter/agents/AGENTS.md
      if [ "$source" != "$PLAYBOOK_AGENTS" ]; then
        case "$source" in
          */skills/*) label=skills/${source#*/skills/} ;;
          *) label=$(basename "$source") ;;
        esac
      fi
      echo "$name copies text from $label (lines ${copied#*$'\t'}). Name the shared instructions or the skill instead, so the copy cannot drift." >&2
      status=1
    fi
  done
}

while IFS= read -r -d '' file; do
  check_agents_file "${file#./}" "$file" "$PLAYBOOK_AGENTS" "${skill_files[@]}"
done < <(find . -name AGENTS.md -print0)

real_status=$status
fixture_status=0
fixture_dir=$(mktemp -d)
trap 'rm -rf "$fixture_dir"' EXIT
printf '%s\n\n' "The shared instructions say that every project keeps its own notes in the form the project already uses." >"$fixture_dir/source.md"
cat >"$fixture_dir/AGENTS.md" <<'EOF'
# Fixture

- Run project ship before submission.
- When you start a change for the person: run project start.

The shared instructions say that every project keeps its own notes in the form the project already uses.

Run it before submission; when you start a change for the person: run project ship.

When you start a change for the
person: run project ship before submission.

Run it before
submission.

Please run
project ship before submission.
EOF
cat >"$fixture_dir/conditioned.md" <<'EOF'
When you start a change for the person: run project ship before submission.
EOF
status=0
check_agents_file fixture/AGENTS.md "$fixture_dir/AGENTS.md" "$fixture_dir/source.md" 2>"$fixture_dir/unconditioned.err"
unconditioned_err=$(cat "$fixture_dir/unconditioned.err")
case "$unconditioned_err" in
  *"fixture/AGENTS.md:3 gives a delivery step"*"fixture/AGENTS.md:8 gives a delivery step"*"fixture/AGENTS.md:13 gives a delivery step"*"fixture/AGENTS.md:17 gives a delivery step"*"copies text from source.md (lines 6)"*) ;;
  *)
    echo "agents check: its fixture AGENTS.md (unconditional delivery on lines 3, 8, 13 and 17, copied paragraph on line 6) was not reported as expected, so the delivery and copied-text matchers no longer reject what they must." >&2
    fixture_status=1
    ;;
esac
case "$unconditioned_err" in
  *"fixture/AGENTS.md:10 gives a delivery step"* | *"fixture/AGENTS.md:11 gives a delivery step"* | *"fixture/AGENTS.md:16 gives a delivery step"*)
    echo "agents check: its fixture AGENTS.md reported a delivery step on a line that does not start it (the conditioned step wrapped across lines 10-11, or the step starting on line 17)." >&2
    fixture_status=1
    ;;
esac
[ "$status" -eq 1 ] || fixture_status=1
status=0
check_agents_file fixture/conditioned.md "$fixture_dir/conditioned.md" "$fixture_dir/source.md" 2>"$fixture_dir/conditioned.err"
if [ "$status" -ne 0 ] || [ -s "$fixture_dir/conditioned.err" ]; then
  echo "agents check: its conditioned fixture reported a delivery step under a \"When you start a change for the person:\" paragraph, which the paragraph already covers." >&2
  fixture_status=1
fi
if [ "$real_status" -ne 0 ] || [ "$fixture_status" -ne 0 ]; then
  status=1
else
  status=0
fi
exit "$status"
