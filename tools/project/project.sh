TEMPLATE_BASE="github:Cody-W-Tucker/dev-templates"

show_help() {
  echo "Usage: project <command> [arguments]"
  echo ""
  echo "Commands:"
  echo "  init <template>       Initialize a flake template in the current directory"
  echo "  new <template> <dir>  Create a new project with the specified template"
  echo "  guide [topic]         Show just-in-time workflow guides (route, sprint, stack, ship)"
  echo "  start <branch> [--from <layer>] [dir]  Create a worktree from origin's default branch or on a stack layer"
  echo "  start --sprint <goal> <part> [dir]  Create a worktree for a sprint part from origin/sprint/<goal>"
  echo "  stack [status]        Show the layers below and above the current branch"
  echo "  stack restack [<layer>]  Rebase the current layer onto the layer below it, or onto a new one"
  echo "  stack pending <note> | clear  Record or clear dependent work that blocks shipping"
  echo "  sprint start <goal>   Create sprint/<goal> from the default branch and push it"
  echo "  sprint ship <goal>    Open the sprint PR into the default branch with its merged part intents"
  echo "  sprint status <goal>  List the sprint's parts with their PR and state"
  echo "  eval [args...]        Run the pinned iets eval with its native arguments"
  echo "  check -- <command> [args...]  Keep a private log and report the check's exit status"
  echo "  check --flake <name>  Build a local flake check, reusing its Nix result"
  echo "  ship '<what the user asked for>'  Submit committed work to No Mistakes"
  echo "  ship --intent-file <path>          Submit it with a longer intent written to a file"
  echo "  ship --base <layer> '<intent>'     Place the branch on that layer, then submit it as a stack layer"
  echo "  ship                  Reattach to the branch's run after a wait expires"
  echo "  status [pr]           Show a PR's head, what the local branch lacks, and the finish command"
  echo "  status --all [dirs...]  Show worktrees, starter, integration, open PRs and check progress"
  echo "  finish <pr> <sha> [<pr> <sha>...]  Squash-merge the reviewed PR or stack heads, run after-merge, print cleanup"
  echo "  remove <branch> <sha>  Remove a merged branch and its worktree when they hold nothing the PR lacks"
  echo "  pr-workflow <sha>     Print a caller for the PR gate and independent CI"
  echo "  audit-workflow <sha> [--team]  Print a daily GitHub protection audit"
  echo "  update-workflow <sha> Print a caller for the pinned weekly input update"
  echo "  docs-workflow <sha>   Print a caller that builds and publishes the docs book"
  echo "  protect [--status|--apply] [--team]  Preview, check or install GitHub protection"
  echo "  protect --passed [--gate] <sha>...  Check protection and that the required checks, or only the PR gate, passed on each head"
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
  guide | start | stack | sprint | check | ship | status | finish | remove | pr-workflow | audit-workflow | update-workflow | docs-workflow | protect)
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
