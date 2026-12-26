status=0
read -ra skill_dirs <<<"$PLAYBOOK_SKILLS"
mapfile -d '' skill_files < <(find "${skill_dirs[@]}" -name '*.md' -print0)
while IFS= read -r -d '' file; do
  name=${file#./}
  while IFS=$'\t' read -r line text; do
    echo "$name:$line gives a delivery step outside a \"When you start a change for the person:\" paragraph, so a pipeline step reading it cannot tell it is not for it: $text" >&2
    status=1
  done < <(delivery_lines "$file")
  for source in "$PLAYBOOK_AGENTS" "${skill_files[@]}"; do
    copied=$(shared_prose_matches "$source" "$file")
    if [ "${copied%%$'\t'*}" -gt 0 ]; then
      label=starter/agents/AGENTS.md
      [ "$source" = "$PLAYBOOK_AGENTS" ] || label=skills/${source#*/skills/}
      echo "$name copies text from $label (lines ${copied#*$'\t'}). Name the shared instructions or the skill instead, so the copy cannot drift." >&2
      status=1
    fi
  done
done < <(find . -name AGENTS.md -print0)
exit "$status"
