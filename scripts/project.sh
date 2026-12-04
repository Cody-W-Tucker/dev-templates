TEMPLATE_BASE="https://flakehub.com/f/Cody-W-Tucker/dev-templates/*"

show_help() {
  echo "Usage: project <command> <template> [directory]"
  echo ""
  echo "Commands:"
  echo "  init <template>       Initialize a flake template in the current directory"
  echo "  new <template> <dir>  Create a new project with the specified template"
  echo ""
  echo "Available templates:"
  echo "  $PROJECT_TEMPLATES"
}

if [ $# -lt 1 ]; then
  show_help
  exit 1
fi

case "$1" in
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
  help | --help | -h)
    show_help
    ;;
  *)
    echo "Unknown command: $1"
    show_help
    exit 1
    ;;
esac
