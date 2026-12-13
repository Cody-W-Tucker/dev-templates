status=0
fix="cp -rT --no-preserve=mode \"\$(nix build --no-link --print-out-paths .#prompts)/templates\" src"
for name in $TEMPLATE_NAMES; do
  built=$PROMPTS/templates/$name
  if [ ! -d "$built" ]; then
    echo "src/$name has no templates/$name artifact in prompter, so its agent instructions have no source. Add one there and update the prompter input." >&2
    status=1
    continue
  fi
  for file in "$built"/* "$built"/.[!.]*; do
    [ -e "$file" ] || continue
    rel=${file#"$built"/}
    if ! cmp -s "$file" "$TEMPLATES/$name/$rel"; then
      echo "src/$name/$rel differs from prompter's templates/$name/$rel, its source. Edit the fragments in prompter and update the prompter input, then copy the build into the templates: $fix" >&2
      status=1
    fi
  done
  for seed in "$TEMPLATES/$name"/* "$TEMPLATES/$name"/.[!.]*; do
    [ -e "$seed" ] || continue
    rel=${seed#"$TEMPLATES/$name"/}
    if [ ! -e "$built/$rel" ]; then
      echo "src/$name/$rel has no counterpart in prompter's templates/$name, its source. Edit the fragments in prompter and update the prompter input, then copy the build into the templates: $fix" >&2
      status=1
    fi
  done
done
exit "$status"
