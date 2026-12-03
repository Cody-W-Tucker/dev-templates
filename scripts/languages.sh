language_for_extension() {
  case "$1" in
    nix) echo nix ;;
    sh | bash) echo bash ;;
    ts | mts | cts) echo typescript ;;
    tsx) echo tsx ;;
    js | mjs | cjs | jsx) echo javascript ;;
    py) echo python ;;
    go) echo go ;;
    rs) echo rust ;;
    ex | exs) echo elixir ;;
    rb) echo ruby ;;
    java) echo java ;;
    kt) echo kotlin ;;
    c | h) echo c ;;
    cc | cpp | hpp) echo cpp ;;
    lua) echo lua ;;
  esac
}

project_languages() {
  git ls-files | sed -n 's/.*\.\([A-Za-z0-9]*\)$/\1/p' | sort -u | while read -r ext; do
    language_for_extension "$ext"
  done | sort -u
}

rule_language() {
  awk '/^language:/ {print tolower($2); exit}' "$1"
}

rule_id() {
  awk '/^id:/ {print $2; exit}' "$1"
}

lesson_of_rule() {
  local id language
  id=$(rule_id "$1")
  language=$(rule_language "$1")
  echo "${id%-"$language"}"
}
