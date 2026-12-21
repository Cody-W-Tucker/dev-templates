playbook_new_tests() {
  local base=${1:-} ref path name
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
  if [ -z "$base" ]; then
    for ref in refs/remotes/origin/HEAD refs/remotes/origin/main refs/remotes/origin/master refs/heads/main refs/heads/master HEAD; do
      if base=$(git merge-base "$ref" HEAD 2>/dev/null); then
        break
      fi
    done
    if [ -z "$base" ]; then
      base=$(git hash-object -t tree --stdin </dev/null)
    fi
  fi
  {
    git diff --no-renames --diff-filter=A --name-only -z "$base" -- || return 1
    git ls-files --others --exclude-standard -z
  } | while IFS= read -r -d '' path; do
    name=${path##*/}
    case "$name" in
      *.py | *.js | *.jsx | *.ts | *.tsx | *.mjs | *.cjs | *.mts | *.cts | *.go | *.rs | *.rb | *.sh | *.bash | *.bats | *.nix | *.java | *.kt | *.swift | *.cs | *.php | *.cpp | *.c | *.exs | *.lua | *.dart | *.scala) ;;
      *) continue ;;
    esac
    case "$name" in
      test_* | test-* | test.* | *.test.* | *.spec.* | *_test.* | *_spec.rb | *_test.exs | *-test.* | *Test.java | *Test.kt | *Tests.swift | *Tests.cs | *Test.php | *.bats) ;;
      *)
        case "/$path" in
          */tests/* | */test/* | */__tests__/* | */spec/*) ;;
          *) continue ;;
        esac
        ;;
    esac
    printf '  %q\n' "$path"
  done
}
