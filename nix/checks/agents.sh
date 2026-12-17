set -euo pipefail

temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export HOME="$temp/home"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
mkdir "$HOME"
locked='nix run --inputs-from . playbook#'
floating='nix run github:Cody-W-Tucker/dev-templates#'

git init -q -b main "$temp/locked"
cd "$temp/locked"
printf '{"nodes":{"root":{"inputs":{"playbook":"playbook"}}}}\n' >flake.lock
printf '# Agent instructions\n' >AGENTS.md
playbook-open bash nix
grep -qxF '## Playbook' AGENTS.md
grep -qF "${locked}playbook-agents -- show" AGENTS.md
grep -qx '  - nix' checks/playbook.yml
test -L .agents/skills/playbook-update
if grep -q 'project start' AGENTS.md; then
  echo "AGENTS.md carries a copy of the shared instructions, which an update cannot change" >&2
  exit 1
fi
cp AGENTS.md "$temp/before"
playbook-open bash nix
playbook-agents adopt
cmp AGENTS.md "$temp/before"
playbook-agents show >"$temp/shown"
grep -qF "${locked}playbook-rules" "$temp/shown"
for heading in '## Checks' '## Decisions' '## Making changes' '## Reporting'; do
  grep -qxF "$heading" "$temp/shown"
done

git init -q -b main "$temp/floating"
cd "$temp/floating"
printf '# Agent instructions\n\n## Making Changes\n\nAsk first.\n' >AGENTS.md
cp AGENTS.md "$temp/before"
playbook-agents init
cmp AGENTS.md "$temp/before"
playbook-agents adopt | grep -qF '## Making changes'
grep -qx 'Ask first\.' AGENTS.md
grep -qF "${floating}playbook-agents -- show" AGENTS.md
playbook-agents show >"$temp/shown"
if grep -F -- '--inputs-from' AGENTS.md "$temp/shown"; then
  echo "a project with no playbook input was told to resolve the playbook from its inputs" >&2
  exit 1
fi

git init -q -b main "$temp/aliased"
cd "$temp/aliased"
printf '{"nodes":{"root":{"inputs":{"pb":"pb"}},"pb":{"original":{"repo":"dev-templates"}}}}\n' >flake.lock
printf '# Agent instructions\n' >AGENTS.md
playbook-agents adopt
grep -qF 'nix run --inputs-from . pb#playbook-agents -- show' AGENTS.md
playbook-agents show >"$temp/shown"
grep -qF 'nix run --inputs-from . pb#playbook-rules' "$temp/shown"
if grep -qF "${floating}playbook-agents" AGENTS.md "$temp/shown"; then
  echo "a project locking the playbook under another name was pointed at the newest published playbook instead of its lock" >&2
  exit 1
fi
