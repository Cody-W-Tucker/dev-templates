if [ "$#" -eq 0 ]; then
  echo "Usage: playbook-open LANGUAGE ..." >&2
  exit 2
fi
playbook-skills
playbook-agents init
playbook-rules init "$@"
