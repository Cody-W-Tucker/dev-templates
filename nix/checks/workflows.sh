playbook_project_root() { pwd -P; }
status=0
expect_pipe() {
  local expected=$1 name=$2 script=$3 got
  got=$(workflow_script_has_pipe "$script")
  if [ "$got" != "$expected" ]; then
    echo "workflow scanner case '$name': expected pipe verdict $expected, got $got for script: $script" >&2
    status=1
  fi
}
expect_pipe 1 plain-pipe 'foo | bar'
expect_pipe 1 pipe-before-pipefail 'foo | bar
set -o pipefail'
expect_pipe 0 pipefail-first 'set -o pipefail
foo | bar'
expect_pipe 0 pipefail-echo 'set -eo pipefail
foo | bar'
expect_pipe 1 pipe-after-pipefail-cleared 'set -o pipefail
set +o pipefail
foo | bar'
expect_pipe 0 subshell-guarded-inside '(set -o pipefail; a | b)'
expect_pipe 1 pipe-after-subshell '(set -o pipefail; a | b)
c | d'
expect_pipe 0 pipefail-inherited-into-subshell 'set -o pipefail
(a | b)'
expect_pipe 1 quoted-substitution-pipe $'version="$(git describe --tags | cut -d- -f1)"'
expect_pipe 0 quoted-substitution-guarded-inside $'version="$(set -o pipefail; git describe --tags | cut -d- -f1)"'
expect_pipe 1 quoted-backtick-pipe $'version="`git describe --tags | cut -d- -f1`"'
expect_pipe 0 pipefail-inherited-into-substitution $'set -o pipefail
x="$(a | b)"'
expect_pipe 1 pipe-after-substitution-set $'x="$(set -o pipefail; a | b)"
c | d'
expect_pipe 0 double-quoted-pipe 'echo "a | b"'
expect_pipe 0 single-quoted-pipe "echo 'a | b'"
expect_pipe 0 comment-pipe '# a | b'
expect_pipe 0 heredoc-pipe 'cat <<EOF
a | b
EOF'
expect_pipe 0 case-pattern-pipe $'case $x in
a|b) run ;;
esac'
expect_pipe 1 function-body-pipefail-leak 'deploy() { set -o pipefail; fetch | tar xz; }
fetch_logs | grep error'
expect_pipe 0 function-body-guarded-inside 'deploy() { set -o pipefail; fetch | tar xz; }'
expect_pipe 1 function-keyword-body-leak 'function deploy { set -o pipefail; fetch | tar xz; }
fetch_logs | grep error'
expect_pipe 1 function-body-param-expansion $'f() { echo ${x}; set -o pipefail; a | b; }
c | d'
expect_pipe 0 plain-brace-group-unscoped '{ set -o pipefail; }
a | b'
expect_pipe 1 brace-group-pipeline-segment-one-line 'a | { set -o pipefail; b | c; }; d | e'
expect_pipe 1 brace-group-pipeline-segment 'a | { set -o pipefail; b | c; }
d | e'
expect_pipe 1 brace-group-first-segment '{ set -o pipefail; a; } | b
c | d'
expect_pipe 1 brace-group-redirect-then-pipe '{ set -o pipefail; fetch; } 2>&1 | tar xz'
expect_pipe 1 brace-group-background-leak '{ set -o pipefail; } &
a | b'
expect_pipe 0 brace-group-redirect-same-shell '{ set -o pipefail; } 2>&1
a | b'
expect_pipe 0 brace-group-and-and-unscoped '{ set -o pipefail; } && a | b'
expect_pipe 0 brace-expansion-is-not-a-group 'echo {a,b}
set -o pipefail
a | b'
expect_pipe 0 or-is-not-a-pipe 'a || b'
expect_pipe 1 pipe-and-stderr 'a |& b'
expect_workflows() {
  local name=$1 expected=$2 content=$3 root got err
  root=$(mktemp -d)
  mkdir -p "$root/.github/workflows"
  printf '%s' "$content" >"$root/.github/workflows/test.yml"
  if err=$(cd "$root" && playbook_check_workflows 2>&1); then got=0; else got=1; fi
  if [ "$got" != "$expected" ]; then
    echo "workflow file case '$name': expected failure $expected, got $got: $err" >&2
    status=1
  fi
  rm -rf "$root"
}
expect_workflows guarded-pipefail-first 0 'jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - run: |
          set -o pipefail
          foo | bar
'
expect_workflows explicit-shell 0 'jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - shell: bash
        run: foo | bar
'
expect_workflows pipe-before-pipefail 1 'jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - name: Build
        run: |
          foo | bar
          set -o pipefail
'
expect_workflows empty-file 1 ''
expect_workflows non-object-file 1 '- just
- a
- list
'
expect_workflows missing-jobs 1 'name: No jobs here
'
exit "$status"
