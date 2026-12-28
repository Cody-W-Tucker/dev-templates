#!/usr/bin/env bash
set -euo pipefail

cd "$(git rev-parse --show-toplevel)"

codegen-openapi-sync

if ! report=$(golangci-lint run 2>&1); then
  echo "golangci-lint run found problems. Fix the code; golangci-lint help linters describes each linter:"
  printf '%s\n' "$report"
  exit 1
fi
