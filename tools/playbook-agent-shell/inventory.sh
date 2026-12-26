tools=()
for tool in git nix project rg fd jq yq python3 node npm strings xxd; do
  if type -P "$tool" >/dev/null; then
    tools+=("$tool")
  fi
done
printf 'Tools: %s\n' "${tools[*]}"
if type -P python3 >/dev/null; then
  status=0
  python3 -P -c 'import yaml' 2>/dev/null || status=$?
  if [ "$status" -eq 0 ] || { [ "$status" -eq 2 ] && python3 -c 'import os, sys; sys.path = [p for p in sys.path if p not in ("", os.getcwd())]; import yaml' 2>/dev/null; }; then
    echo 'Python yaml: available'
  else
    echo 'Python yaml: unavailable'
  fi
fi
if [ -r flake.lock ] && type -P jq >/dev/null; then
  jq -r '"Locked inputs: " + (.nodes[.root].inputs // {} | keys | join(" "))' flake.lock
  echo 'Input source: nix flake metadata --inputs-from . --json NAME | jq -r .path'
fi
