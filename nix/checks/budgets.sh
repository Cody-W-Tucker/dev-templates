instruction_budget=4096
skill_budget=6144
status=0
while IFS= read -r -d '' file; do
  case "$file" in
    ./skills/*/SKILL.md) budget=$skill_budget why="a harness loads the whole file whenever the skill is invoked. Move steps only some tasks need into references/ and link them from a routing table." ;;
    *) budget=$instruction_budget why="every agent working here reads it on every turn. Cut what playbook-agents rules says does not belong, or move it into a skill." ;;
  esac
  bytes=$(wc -c <"$file")
  if [ "$bytes" -gt "$budget" ]; then
    echo "${file#./} is $bytes bytes, over its $budget-byte budget: $why" >&2
    status=1
  fi
done < <(find . -type f -name '*.md' -print0)
exit "$status"
