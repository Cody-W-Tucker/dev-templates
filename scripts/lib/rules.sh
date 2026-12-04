rule_files() {
  if [ -d "$1" ]; then
    find "$1" -type f \( -name '*.yml' -o -name '*.yaml' \) | sort
  fi
}

rule_language() {
  awk '/^language:/ {print tolower($2); exit}' "$1"
}

rule_id() {
  awk '/^id:/ {print $2; exit}' "$1"
}

rule_severity() {
  awk '/^severity:/ {print $2; exit}' "$1"
}

rule_meta() {
  awk -v key="$2" '
    /^metadata:/ {inside = 1; next}
    inside && /^[^[:space:]]/ {inside = 0}
    inside && $1 == key ":" {
      sub(/^[[:space:]]*[^:]+:[[:space:]]*/, "")
      gsub(/^["'\'']|["'\'']$/, "")
      print
      exit
    }' "$1"
}

rule_body() {
  awk '
    /^metadata:/ {inside = 1; next}
    inside && /^[^[:space:]]/ {inside = 0}
    !inside' "$1"
}

rule_hash() {
  rule_body "$1" | sha256sum | cut -c1-16
}

file_hash() {
  if [ -f "$1" ]; then sha256sum "$1" | cut -c1-16; else echo absent; fi
}

lesson_of_rule() {
  local lesson id language
  lesson=$(rule_meta "$1" lesson)
  if [ -n "$lesson" ]; then
    echo "$lesson"
    return
  fi
  id=$(rule_id "$1")
  language=$(rule_language "$1")
  echo "${id%-"$language"}"
}

rule_test_path() {
  local rules=$1 tests=$2 file=$3 relative
  relative=${file#"$rules"/}
  echo "$tests/${relative%.*}-test.yml"
}

rule_test_of() {
  local tests=$1 id=$2
  if [ -d "$tests" ]; then
    grep -rlx --include='*.yml' --include='*.yaml' "id: $id" "$tests" | sort | head -n 1
  fi
}

rule_stamp() {
  local file=$1 hash=$2 test_hash=${3:-absent}
  awk -v hash="$hash" -v test_hash="$test_hash" '
    /^metadata:/ {inside = 1; print; print "  playbook: " hash; print "  playbook-tests: " test_hash; next}
    inside && /^[^[:space:]]/ {inside = 0}
    inside && ($1 == "playbook:" || $1 == "playbook-tests:") {next}
    {print}' "$file" >"$file.tmp"
  if ! grep -q '^metadata:' "$file"; then
    printf 'metadata:\n  playbook: %s\n  playbook-tests: %s\n' "$hash" "$test_hash" >>"$file.tmp"
  fi
  mv "$file.tmp" "$file"
}
