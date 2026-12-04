failures=0
gaps=0

pass() { printf 'ok    %s\n' "$1"; }
fail() {
  printf 'fix   %s\n      %s\n' "$1" "$2"
  failures=$((failures + 1))
}
note() { printf 'note  %s\n      %s\n' "$1" "$2"; }
gap() {
  printf 'gap   %s\n      %s\n' "$1" "$2"
  gaps=$((gaps + 1))
}

input_drvs() {
  nix derivation show "$1" 2>/dev/null | jq -r '.derivations[].inputs.drvs | keys[]' 2>/dev/null || true
}

if ! root=$(git rev-parse --show-toplevel 2>/dev/null); then
  echo "playbook-doctor: run it inside the project's Git repository; the playbook only works on projects kept in Git." >&2
  exit 2
fi
cd "$root"

system=$(nix eval --impure --raw --expr builtins.currentSystem)

if [ -f flake.lock ] && [ "$(jq -r '.nodes.root.inputs.playbook // empty' flake.lock)" != "" ]; then
  pass "flake input: playbook is locked in flake.lock"
else
  fail "flake input" "Add the playbook as a flake input named playbook and lock it; every other piece runs the version that lock pins."
fi

check_names=$(nix eval --json ".#checks.$system" --apply builtins.attrNames 2>/dev/null | jq -r '.[]' || true)
lint_check=""
for name in $check_names; do
  if input_drvs ".#checks.$system.$name" | grep -q -- '-playbook-lint\.drv$'; then
    lint_check=$name
    break
  fi
done
if [ -n "$lint_check" ]; then
  pass "flake checks: checks.$system.$lint_check runs playbook-lint"
else
  fail "flake checks" "Add a check that runs playbook-lint over the project, so nix flake check fails on a finding and no change merges past a lesson."
fi

shell_inputs=$(input_drvs ".#devShells.$system.default")
for tool in playbook-lint playbook-lsp playbook-skills playbook-rules; do
  if grep -q -- "-$tool\.drv$" <<<"$shell_inputs"; then
    pass "dev shell: $tool"
  else
    case "$tool" in
      playbook-lint) why="Put playbook-lint on the default dev shell's path, so the agent can run the checks itself before its turn ends." ;;
      playbook-lsp) why="Put playbook-lsp on the default dev shell's path, so the editor shows findings while code is written." ;;
      playbook-skills) why="Run playbook-skills from the default dev shell's hook, so the skills in the project match the locked playbook version." ;;
      playbook-rules) why="Run playbook-rules init with the project's languages from the default dev shell's hook, so a fresh checkout of this kind of project starts with the playbook's rules." ;;
    esac
    fail "dev shell: $tool" "$why"
  fi
done

turn_attr=""
package_names=$(nix eval --json ".#packages.$system" --apply builtins.attrNames 2>/dev/null | jq -r '.[]' || true)
for name in $package_names; do
  if [ "$(nix eval --raw ".#packages.$system.$name.name" 2>/dev/null || true)" = "playbook-turn-check" ]; then
    turn_attr=$name
    break
  fi
done
if [ -n "$turn_attr" ]; then
  pass "end of turn: packages.$system.$turn_attr is playbook-turn-check"
else
  fail "end of turn" "Expose playbook-turn-check as a package of this flake, so each harness can run it with nix run when an agent turn ends."
fi

if [ -n "$turn_attr" ]; then
  hook="nix run .#$turn_attr"
  if [ -f .claude/settings.json ] && jq -e --arg hook "$hook" '[.hooks.Stop[]?.hooks[]?.command] | any(. == $hook)' .claude/settings.json >/dev/null 2>&1; then
    pass "end of turn: Claude Code runs $hook on Stop"
  else
    fail "end of turn: Claude Code" "Add a Stop hook to .claude/settings.json whose command is $hook, so the agent hears from the checks before it hands the turn back."
  fi
fi

if [ -e opencode.json ] || [ -e opencode.jsonc ] || [ -d .opencode ]; then
  gap "end of turn: OpenCode" "The playbook ships no end-of-turn wiring for OpenCode yet; report it instead of writing a hook by hand."
fi

if [ -f .no-mistakes.yaml ]; then
  if grep -q 'nix flake check' .no-mistakes.yaml; then
    pass "pipeline: .no-mistakes.yaml runs nix flake check"
  else
    fail "pipeline" "Make the pipeline's lint command run nix flake check from a clean worktree, so the playbook checks gate every change."
  fi
else
  fail "pipeline" "Add a pipeline configuration whose lint command runs nix flake check from a clean worktree without an approved .envrc."
fi

if [ -f checks/sgconfig.yml ]; then
  pass "rules: checks/sgconfig.yml keeps this project's rule set local"
  rules_status=$(playbook-rules status --tsv)
  while IFS=$'\t' read -r state id _ detail; do
    case "$state" in
      behind | diverged | disabled-behind) fail "rule $id" "$detail; playbook-rules diff $id shows both versions." ;;
      modified) note "rule $id" "$detail; playbook-rules diff $id shows the change, and playbook-request-feature sends it." ;;
      disabled) note "rule $id" "$detail" ;;
      missing) note "rule $id" "$detail; add it with playbook-rules add $id, or leave it out." ;;
    esac
  done <<<"$rules_status"
else
  fail "rules" "Run playbook-rules add and commit checks/sgconfig.yml with the rules this project wants to carry."
fi

covered=$(for rule in $(rule_files "$PLAYBOOK_RULES") $(rule_files checks/rules); do rule_language "$rule"; done | sort -u)
for lang in $(project_languages); do
  if ! grep -qx "$lang" <<<"$covered"; then
    gap "lessons: $lang" "No rule covers $lang yet, here or in the playbook; run playbook-fit for the lessons and a reference rule to start from."
  fi
done

if [ "$failures" -gt 0 ]; then
  printf '\n%s piece(s) to fix, %s gap(s) to report.\n' "$failures" "$gaps"
  exit 1
fi
printf '\nWiring complete; %s gap(s) to report.\n' "$gaps"
