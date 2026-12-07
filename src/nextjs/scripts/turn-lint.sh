#!/usr/bin/env bash
set -euo pipefail

root=$(git rev-parse --show-toplevel 2>/dev/null || pwd -P)
cd "$root"

[ -f package.json ] || exit 0

if [ ! -d node_modules ]; then
  echo "node_modules is missing, so npm run lint could not check the code and design rules. Run npm install, or sh scripts/with-check-tools.sh setup in a clean worktree."
  exit 1
fi

if ! report=$(npm run --silent lint 2>&1); then
  echo "npm run lint found problems. For a systomic finding, read the rule at https://systomic.dev/rules/<rule>.md before changing the code:"
  printf '%s\n' "$report"
  exit 1
fi
