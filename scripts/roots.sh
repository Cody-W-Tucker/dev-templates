usage() {
  cat <<'EOF'
Usage: playbook-roots
       playbook-roots needs [NAME]

List the project's roots that no need explains. A root is something nothing
in the project uses, because its user is outside it: a service a phone
reaches, a package a person runs, an entry point another program calls.
The code is the map for everything else; this lists only where it ends.

In a flake with nixosConfigurations, every host and Home Manager user is
read from evaluation and compared with its playbook.needs entries, and a
need whose roots are gone is listed too. In code, the language's own
dead-code tool from the dev shell lists what nothing calls, minus the
servedBy names of needs.nix: each is dead, or a root whose need is
undeclared.

`needs` prints every host's needs as a tree instead: each need with its
experience, the roots that serve it on each host, and its parts beneath
it. NAME shows one need and its parts.

This is a report: it always exits 0.
EOF
}

mode=roots
case ${1-} in
  -h | --help)
    usage
    exit 0
    ;;
  "") ;;
  needs)
    mode=needs
    [ "$#" -le 2 ] || {
      usage >&2
      exit 2
    }
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
cd "$root"
printed=0

heading() {
  [ "$printed" -eq 0 ] || echo
  printed=1
  printf '%s\n' "$1"
}

hosts() {
  local list host result count
  list=$(flake_hosts "$root")
  [ -n "$list" ] || return 0
  while IFS= read -r host; do
    if ! result=$(host_roots "$root" "$host" 2>/dev/null); then
      heading "$host does not evaluate, so its roots are unknown. nix eval .#nixosConfigurations.$host.config.system.build.toplevel.drvPath shows why."
      continue
    fi
    count=$(jq '.roots' <<<"$result")
    heading "$host: $count roots, $(jq '.unserved | length' <<<"$result") that no need explains:"
    unserved_roots <<<"$result" | awk -F '\t' '{ printf "  %s (%s)\n", $1, $2 }'
    if [ "$(jq '.lost | length' <<<"$result")" -gt 0 ]; then
      heading "$host: needs whose roots are gone. Name what serves each one now, or delete the need:"
      lost_needs <<<"$result" | awk -F '\t' '{ printf "  `%s` names %s\n", $1, $2 }'
    fi
  done <<<"$list"
}

served() {
  [ -f needs.nix ] || return 0
  nix eval --json --file needs.nix --apply \
    'n: let v = if builtins.isFunction n then n { } else n; in builtins.concatMap (x: x.servedBy or [ ]) (builtins.attrValues v)' 2>/dev/null |
    jq -r '.[]' 2>/dev/null || true
}

unexplained() {
  local names=$1
  if [ -s "$names" ]; then
    grep -vwF -f "$names" || true
  else
    cat
  fi
}

report_code() {
  local language=$1 tool=$2 found=$3 names=$4
  found=$(unexplained "$names" <<<"$found" | sed '/^[[:space:]]*$/d')
  [ -n "$found" ] || return 0
  heading "$language code nothing in the project calls ($tool). Each is dead, so delete it, or a root something outside calls, so name it in the servedBy of a need in needs.nix:"
  printf '%s\n' "$found" | sed 's/^/  /'
}

missing_tool() {
  heading "$1: $2 is not on PATH, so its roots are not listed. $3"
}

code() {
  local names files
  names=$(mktemp)
  served >"$names"

  files=$(git ls-files '*.py' 2>/dev/null || true)
  if [ -n "$files" ]; then
    if command -v vulture >/dev/null; then
      report_code Python vulture "$(xargs vulture --min-confidence 60 <<<"$files" 2>/dev/null || true)" "$names"
    else
      missing_tool Python vulture "The playbook python template's dev shell carries it."
    fi
  fi

  if [ -n "$(git ls-files '*.go' 2>/dev/null || true)" ]; then
    if command -v deadcode >/dev/null; then
      report_code Go deadcode "$(deadcode ./... 2>/dev/null || true)" "$names"
    else
      missing_tool Go deadcode "The playbook go template's dev shell carries it, from gotools."
    fi
  fi

  if [ -f package.json ]; then
    if [ -x node_modules/.bin/knip ]; then
      report_code JavaScript knip "$(node_modules/.bin/knip --no-progress --reporter compact 2>/dev/null || true)" "$names"
    else
      missing_tool JavaScript knip "Add it to devDependencies with your package manager."
    fi
  fi

  rm -f "$names"
}

tree() {
  local top=$1 list host out tmp
  list=$(flake_hosts "$root")
  if [ -z "$list" ]; then
    echo "No NixOS hosts, so no needs to show."
    return 0
  fi
  tmp=$(mktemp)
  while IFS= read -r host; do
    if ! out=$(host_roots "$root" "$host" 2>/dev/null); then
      heading "$host does not evaluate, so its roots are unknown. nix eval .#nixosConfigurations.$host.config.system.build.toplevel.drvPath shows why."
      continue
    fi
    jq --arg host "$host" '[.needs[] | . + {host: $host}]' <<<"$out" >>"$tmp" || true
  done <<<"$list"
  jq -rs --arg top "$top" -f "$PLAYBOOK_NEEDS_TREE" "$tmp"
  rm -f "$tmp"
}

if [ "$mode" = needs ]; then
  tree "${2-}"
  exit 0
fi

if [ -f flake.nix ]; then
  hosts
fi
code
[ "$printed" -eq 1 ] || echo "No roots found: no NixOS hosts, and no code a dead-code tool here can read."
exit 0
