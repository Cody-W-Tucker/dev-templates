project_guide() {
  if [ "$#" -eq 0 ]; then
    cat "$PROJECT_GUIDES/index.md"
    return 0
  fi
  [ "$#" -eq 1 ] || project_error "$(project_usage guide)"
  case "$1" in
    route | stack | ship)
      cat "$PROJECT_GUIDES/$1.md"
      ;;
    *)
      project_error "Unknown guide topic: $1 (available: route, stack, ship)"
      ;;
  esac
}
