set -euo pipefail

doctor=$1
system=$2
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export HOME="$temp/home"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
mkdir -p "$HOME" "$temp/bin"

{
  printf '#!%s\n' "$BASH"
  cat <<'EOF'
case "$*" in
  "protect --status") ;;
  *) exit 99 ;;
esac
case "$PROTECT_MODE" in
  ok)
    echo "Protection audit for owner/demo (branch main, solo):"
    echo "  Managed ruleset: present"
    echo "Playbook PR protection is effective on owner/demo."
    ;;
  missing)
    echo "Protection issue: Require the Playbook CI / Verify check from GitHub Actions with strict matching." >&2
    echo "project: Playbook PR protection is not effective on owner/demo." >&2
    exit 1
    ;;
  unsupported-summary)
    echo "Protection audit for owner/demo (branch main, solo):"
    echo "  Actions: enabled=true allowed_actions=all sha_pinning_required=unsupported sha_pinning_supported=false workflows_sha_pinned=true workflow_files=1"
    echo "Protection issue: Protect the default branch from deletion." >&2
    echo "project: Playbook PR protection is not effective on owner/demo." >&2
    exit 1
    ;;
  offline)
    echo "project: Could not read repository settings for owner/demo (HTTP 000)." >&2
    exit 1
    ;;
  inaccessible)
    echo "Protection blocker: Repository rulesets are inaccessible or unsupported for owner/demo." >&2
    echo "project: Playbook PR protection is not effective on owner/demo." >&2
    exit 1
    ;;
  *) exit 99 ;;
esac
EOF
} >"$temp/bin/project"
{
  printf '#!%s\n' "$BASH"
  cat <<EOF
case "\$*" in
  *builtins.currentSystem*) echo "$system" ;;
  *) exit 1 ;;
esac
EOF
} >"$temp/bin/nix"
chmod +x "$temp/bin/project" "$temp/bin/nix"
export PATH="$temp/bin:$PATH"

git init -q -b main "$temp/repo"
cd "$temp/repo"
git remote add origin git@github.com:owner/demo.git

run() {
  PROTECT_MODE=$1 "$doctor" >"$temp/$1.out" 2>&1 || true
}

run ok
grep -qxF 'ok    protection: Playbook PR protection is effective on owner/demo.' "$temp/ok.out"
if grep -q '^fix   protection' "$temp/ok.out"; then
  echo "doctor failed protection although project protect --status passed" >&2
  exit 1
fi

run missing
grep -q '^fix   protection' "$temp/missing.out"
grep -q 'project protect --apply' "$temp/missing.out"
grep -q 'project protect --status' "$temp/missing.out"

run unsupported-summary
grep -q '^fix   protection' "$temp/unsupported-summary.out"
if grep -q '^note  protection: not verified' "$temp/unsupported-summary.out"; then
  echo "doctor treated a summary unsupported value as unverified protection" >&2
  exit 1
fi

mkdir -p .github/workflows
printf '      team: true\n' >.github/workflows/protection.yml
printf '    uses: Cody-W-Tucker/dev-templates/.github/workflows/protection.yml@0000000000000000000000000000000000000000\n' >>.github/workflows/protection.yml
PROTECT_MODE=ok "$doctor" >"$temp/team.out" 2>&1 || true
grep -qxF 'ok    protection: Playbook PR protection is effective on owner/demo.' "$temp/team.out"
rm -rf .github

for mode in offline inaccessible; do
  run "$mode"
  grep -q '^note  protection: not verified' "$temp/$mode.out"
  if grep -q '^fix   protection' "$temp/$mode.out"; then
    echo "doctor reported a protection fix when protection could not be checked ($mode)" >&2
    exit 1
  fi
  grep -q 'not fully adopted until it passes' "$temp/$mode.out"
done

git init -q -b main "$temp/local"
cd "$temp/local"
run local
grep -q '^note  protection: not verified' "$temp/local.out"
if grep -qE '^(fix   protection|ok    protection)' "$temp/local.out"; then
  echo "doctor judged protection for a repository without a GitHub origin" >&2
  exit 1
fi
