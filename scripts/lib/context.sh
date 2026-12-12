playbook_context() {
  local base target path failed=0
  if [ "$#" -gt 1 ]; then
    echo "usage: playbook-lint --context [base-commit]" >&2
    return 2
  fi
  if [ "$#" -eq 1 ]; then
    base=$(git rev-parse --verify --end-of-options "$1^{commit}") || return 2
  else
    target=$(git symbolic-ref -q refs/remotes/origin/HEAD) || target=refs/remotes/origin/main
    if ! base=$(git merge-base HEAD "$target"); then
      echo "Cannot compare with $target. Fetch the target history or pass playbook-lint --context <base-commit>." >&2
      return 2
    fi
  fi
  git diff --cached --no-renames --diff-filter=A --name-only -z "$base" -- |
    {
      while IFS= read -r -d '' path; do
        case "/${path,,}" in
          */plan/* | */plans/* | */archive/* | */archives/*)
            printf 'New tracked plan/archive path: %q\n' "$path" >&2
            failed=1
            ;;
        esac
      done
      if [ "$failed" -ne 0 ]; then
        echo "Keep plans and archives out of Git. Before removing a file, verify each outstanding item is shipped or recorded in the issue tracker. If you cannot verify that, preserve the work and ask the owner." >&2
        return 1
      fi
    }
}
