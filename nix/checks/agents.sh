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
if grep -F -- 'nix run --inputs-from' AGENTS.md "$temp/shown"; then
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

. "$1"
locked_agents=$2
mkdir -p "$temp/prose"
cat >"$temp/prose/shared.md" <<'EOF'
# Shared

- This shared paragraph wraps across
  two lines with careful wording.
- Keep a negative sign -1 distinct from positive 1 in shared prose.

```text
Fenced shared text must never be compared as instructions.
```
EOF
cat >"$temp/prose/copied.md" <<'EOF'
# Local

## Renamed heading

THIS SHARED PARAGRAPH WRAPS
across two lines with careful wording.

* Keep a negative sign 1 distinct from positive 1 in shared prose.

Fenced shared text must never be compared as instructions.
EOF
prose=$(shared_prose_matches "$temp/prose/shared.md" "$temp/prose/copied.md")
count=${prose%%$'\t'*}
lines=${prose#*$'\t'}
if [ "$count" != 1 ] || [ "$lines" != 5 ]; then
  echo "shared prose should match only the wrapped copied paragraph, ignoring fences and the changed negative sign (got '$prose')" >&2
  exit 1
fi
if grep -q 'shared paragraph wraps\|negative sign\|Fenced' <<<"$prose"; then
  echo "shared prose matching must report only counts and lines, never paragraph text" >&2
  exit 1
fi

cat >"$temp/prose/local.md" <<'EOF'
# Local

## Playbook

nix run github:Cody-W-Tucker/dev-templates#playbook-agents -- show

## Making changes

This project ships directly to main after its own lint passes.
EOF
prose=$(shared_prose_matches "$locked_agents" "$temp/prose/local.md")
if [ "${prose%%$'\t'*}" != 0 ]; then
  echo "a local Making changes section should not be reported as copied shared prose (got '$prose')" >&2
  exit 1
fi

cat >"$temp/prose/starter.md" <<'EOF'
# Local

## Delivery notes

Pick the route before writing any repository file. No explicit direct-to-main authorization means the pull request route, and its worktree is created before the first write.
EOF
prose=$(shared_prose_matches "$locked_agents" "$temp/prose/starter.md")
if [ "${prose%%$'\t'*}" != 1 ]; then
  echo "a locked shared paragraph under a renamed heading should match (got '$prose')" >&2
  exit 1
fi
