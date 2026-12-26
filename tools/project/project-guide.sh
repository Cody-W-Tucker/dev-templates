project_guide() {
  local guides="$PROJECT_GUIDES/references"
  if [ "$#" -eq 0 ]; then
    cat "$guides/index.md"
    return 0
  fi
  [ "$#" -eq 1 ] || project_error "$(project_usage guide)"
  case "$1" in
    route | sprint | stack | ship)
      cat "$guides/$1.md"
      ;;
    *)
      project_error "Unknown guide topic: $1 (available: route, sprint, stack, ship)"
      ;;
  esac
}
