#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

base=${1:-}
if [ -z "$base" ]; then
  if [ -z "$(git remote)" ]; then
    echo "No remote to compare the API with, so there are no published callers to break."
    exit 0
  fi
  default=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD || echo origin/main)
  if ! base=$(git merge-base HEAD "$default"); then
    echo "Cannot find where this branch left $default. Fetch the full history, or name a revision: api-breaking <revision>" >&2
    exit 1
  fi
fi

if [ -z "$(git ls-tree "$base" -- api/openapi.yaml)" ]; then
  echo "$base has no api/openapi.yaml, so this API is new."
  exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/old" "$work/new"
git archive "$base" api | tar -x -C "$work/old"
cp -r api "$work/new"

allowed=()
if [ -f api/breaking-allowed.txt ]; then
  allowed=(--err-ignore new/api/breaking-allowed.txt)
fi

cd "$work"
if ! oasdiff breaking --format singleline --fail-on ERR "${allowed[@]}" old/api/openapi.yaml new/api/openapi.yaml; then
  echo "This change breaks existing callers of the API. Keep the old shape working, or, when the person agrees to break it, copy each error line above into api/breaking-allowed.txt." >&2
  exit 1
fi
