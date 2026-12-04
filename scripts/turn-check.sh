input=$(cat || true)
if [ "$(jq -r '.stop_hook_active // false' <<<"$input" 2>/dev/null)" = "true" ]; then
  exit 0
fi
if ! report=$(playbook-lint 2>&1); then
  printf '%s\n' "$report" >&2
  exit 2
fi
