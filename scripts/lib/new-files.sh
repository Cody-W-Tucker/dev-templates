playbook_new_tests() {
  local base=${1:-} ref path name tmp
  local has_head=false found=0
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
  if git rev-parse --verify --quiet HEAD >/dev/null 2>&1; then
    has_head=true
  fi
  if [ -z "$base" ]; then
    if [ "$has_head" = true ]; then
      for ref in refs/remotes/origin/HEAD '@{upstream}' refs/remotes/origin/main refs/remotes/origin/master refs/heads/main refs/heads/master; do
        if base=$(git merge-base "$ref" HEAD 2>/dev/null); then
          found=1
          break
        fi
      done
    fi
    if [ "$found" -eq 0 ]; then
      if [ "$has_head" = true ]; then
        base=HEAD
      elif ! base=$(git hash-object -t tree --stdin </dev/null); then
        printf 'playbook_new_tests: could not compute the empty tree\n' >&2
        return 1
      fi
    fi
  fi
  tmp=$(mktemp) || {
    printf 'playbook_new_tests: could not create a temporary file\n' >&2
    return 1
  }
  if ! git diff --no-renames --diff-filter=A --name-only -z "$base" -- >"$tmp"; then
    rm -f -- "$tmp"
    printf 'playbook_new_tests: git diff against %s failed\n' "$base" >&2
    return 1
  fi
  if ! git ls-files --others --exclude-standard -z >>"$tmp"; then
    rm -f -- "$tmp"
    printf 'playbook_new_tests: git ls-files failed\n' >&2
    return 1
  fi
  while IFS= read -r -d '' path; do
    name=${path##*/}
    case "/$path" in
      */fixtures/* | */testdata/* | */__snapshots__/* | */snapshots/* | */e2e/* | */cypress/* | */tests/* | */test/* | */__tests__/*)
        printf '  %q\n' "$path"
        continue
        ;;
    esac
    case "$name" in
      *.py | *.js | *.jsx | *.ts | *.tsx | *.mjs | *.cjs | *.mts | *.cts | *.go | *.rs | *.rb | *.sh | *.bash | *.bats | *.nix | *.java | *.kt | *.swift | *.cs | *.php | *.cpp | *.c | *.exs | *.lua | *.dart | *.scala | *.feature | *.snap) ;;
      *) continue ;;
    esac
    case "$name" in
      test_* | test-* | test.* | *.test.* | *.spec.* | *_test.* | *_tests.* | *_spec.rb | spec_*.rb | *_test.exs | *-test.* | *Test.java | *Test.kt | *Tests.swift | *Tests.cs | *Test.php | *.bats | conftest.py | *.snap | *.feature) ;;
      *)
        case "/$path" in
          /spec/*)
            case "$name" in
              *.rb | *.js | *.jsx | *.ts | *.tsx | *.mjs | *.cjs | *.mts | *.cts) ;;
              *) continue ;;
            esac
            ;;
          *) continue ;;
        esac
        ;;
    esac
    printf '  %q\n' "$path"
  done <"$tmp"
  rm -f -- "$tmp"
}
