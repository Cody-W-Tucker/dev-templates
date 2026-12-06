set -euo pipefail

check=$1
with_note=$2
with_failure=$3
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
export HOME="$temp/home" XDG_STATE_HOME="$temp/state"
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.org
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.org
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
export TURN_TEST_RUNS="$temp/runs"
mkdir -p "$HOME" "$temp/bin"
: >"$TURN_TEST_RUNS"

cat >"$temp/bin/nix" <<STUB
#!$BASH
args="\$*"
case "\$args" in
  *"--apply builtins.attrNames"*)
    [ "\${TURN_TEST_MODE-}" != plain ] || { echo "error: no nixosConfigurations" >&2; exit 1; }
    echo '["good","bad"]'
    ;;
  *drvPath*)
    echo "\$args" >>"\$TURN_TEST_RUNS"
    case "\$args" in
      *"git+file://"*"?rev="*)
        echo "evaluation warning: old warning" >&2
        echo /nix/store/base
        ;;
      *'"good"'*)
        echo "evaluation warning: old warning" >&2
        echo "evaluation warning: new warning" >&2
        echo /nix/store/good
        ;;
      *'"bad"'*)
        echo "error: the bad host broke" >&2
        exit 1
        ;;
    esac
    ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$temp/bin/nix"
export PATH="$temp/bin:$PATH"

runs() { wc -l <"$TURN_TEST_RUNS" | tr -d ' '; }
fail() {
  printf '%s\n' "$1" >&2
  exit 1
}

git init -q --bare -b main "$temp/origin.git"
git clone -q "$temp/origin.git" "$temp/repo" 2>/dev/null
cd "$temp/repo"
echo '{ outputs = _: { }; }' >flake.nix
echo '{ }' >host.nix
git add flake.nix host.nix
git commit -qm base
git push -q origin HEAD
git remote set-head origin -a >/dev/null

out=$("$check") || fail "an unchanged flake should pass: $out"
[ "$(runs)" -eq 0 ] || fail "hosts should not be evaluated when no .nix file changed"

echo '{ enable = true; }' >host.nix
status=0
out=$("$check") || status=$?
[ "$status" -eq 1 ] || fail "a broken host should fail the turn (status $status): $out"
grep -q "bad no longer evaluates" <<<"$out" || fail "the broken host should be named: $out"
grep -q "the bad host broke" <<<"$out" || fail "the evaluation error should be shown: $out"
grep -q "New evaluation warnings on good" <<<"$out" || fail "the new warning should be reported: $out"
grep -q "new warning" <<<"$out" || fail "the new warning text should be shown: $out"
if grep -q "old warning" <<<"$out"; then fail "a warning the base already had is not new: $out"; fi

before=$(runs)
"$check" >/dev/null || true
[ "$(runs)" -eq $((before + 2)) ] || fail "the base's warnings should be cached per merge base"

TURN_TEST_MODE=plain "$check" >/dev/null || fail "a flake without nixosConfigurations should pass"

status=0
out=$(TURN_TEST_MODE=plain "$with_note") || status=$?
[ "$status" -eq 0 ] || fail "a step's note should not fail the turn: $out"
[ "$out" = "routing changed" ] || fail "the step's note should be printed: $out"

status=0
out=$(TURN_TEST_MODE=plain "$with_failure") || status=$?
[ "$status" -eq 1 ] || fail "a failing step should fail the turn"
grep -q "step found a problem" <<<"$out" || fail "the failing step's report should be printed: $out"
grep -q "routing changed" <<<"$out" || fail "every step should run: $out"
