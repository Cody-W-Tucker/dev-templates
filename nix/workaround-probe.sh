set -uo pipefail
name=$1
breaks=$2
reproduce=$3
"$reproduce"
status=$?
case $status in
  0) exit 0 ;;
  1)
    printf 'Workaround `%s` no longer reproduces what it works around: %s\nConfirm upstream fixed it, then remove the workaround and its entry.\n' "$name" "$breaks" >&2
    ;;
  *)
    printf 'The probe for workaround `%s` failed with status %s before it could tell whether this still happens: %s\nFix the probe; exit 0 means it still breaks, 1 means it no longer does.\n' "$name" "$status" "$breaks" >&2
    ;;
esac
exit 1
