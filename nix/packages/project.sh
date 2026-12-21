TEMPLATE_BASE="github:Cody-W-Tucker/dev-templates"

show_help() {
  echo "Usage: project <command> [arguments]"
  echo ""
  echo "Commands:"
  echo "  init <template>       Initialize a flake template in the current directory"
  echo "  new <template> <dir>  Create a new project with the specified template"
  echo "  guide [topic]         Show just-in-time workflow guides (route, goal, ship)"
  echo "  start <branch> [--from <base>] [dir]  Create a worktree from origin's default branch or a local branch"
  echo "  integrate <branch>    Merge a worker branch into the current goal branch and remove its worktree"
  echo "  goal pending <note> | clear | status  Record, clear or show goal membership and pending work"
  echo "  eval [args...]        Run the pinned iets eval with its native arguments"
  echo "  check -- <command> [args...]  Keep a private log and report the check's exit status"
  echo "  check --flake <name>  Build a local flake check, reusing its Nix result"
  echo "  ship '<what the user asked for>'  Submit committed work to No Mistakes"
  echo "  ship --intent-file <path>          Submit it with a longer intent written to a file"
  echo "  ship                  Reattach to the branch's run after a wait expires"
  echo "  status [pr]           Show a PR's head, what the local branch lacks, and the finish command"
  echo "  status --all [dirs...]  Show worktrees, starter, integration, open PRs and check progress"
  echo "  finish <pr> <sha>     Squash-merge the reviewed PR head, run after-merge, print cleanup"
  echo "  pr-workflow <sha>     Print a caller for the PR gate and independent CI"
  echo "  audit-workflow <sha> [--team]  Print a daily GitHub protection audit"
  echo "  update-workflow <sha> Print a caller for the pinned weekly input update"
  echo "  docs-workflow <sha>   Print a caller that builds and publishes the docs book"
  echo "  protect [--status|--apply] [--team]  Preview, check or install GitHub protection"
  echo ""
  echo "Available templates:"
  echo "  $PROJECT_TEMPLATES"
}

if [ $# -lt 1 ]; then
  show_help
  exit 1
fi

case "$1" in
  eval)
    shift
    exec "$PLAYBOOK_IETS" eval "$@"
    ;;
  init)
    if [ $# -lt 2 ]; then
      echo "Error: Template name required"
      show_help
      exit 1
    fi
    echo "Initializing $2 template in current directory..."
    nix flake init --template "${TEMPLATE_BASE}#$2"
    echo "Initialized $2 project!"
    echo "Run: direnv allow"
    ;;
  new)
    if [ $# -lt 3 ]; then
      echo "Error: Template name and directory required"
      show_help
      exit 1
    fi
    echo "Creating new $2 project in $3..."
    nix flake new --template "${TEMPLATE_BASE}#$2" "$3"
    echo "Created $2 project in $3"
    echo "Run: cd $3 && direnv allow"
    ;;
  guide | start | integrate | goal | check | ship | status | finish | pr-workflow | audit-workflow | update-workflow | docs-workflow | protect)
    command_name=$1
    shift
    case "${1-}" in
      --help | -h) project_usage "$command_name" ;;
      *) "project_${command_name//-/_}" "$@" ;;
    esac
    ;;
  help | --help | -h)
    show_help
    ;;
  *)
    echo "Unknown command: $1"
    show_help
    exit 1
    ;;
esac
