playbook_check_workflows() {
  local root rel file json entries job_b64 step_b64 shell_b64 windows run_b64
  local job step shell script ast status=0
  local -a files=()
  root=$(playbook_project_root)
  shopt -s nullglob
  files=(
    "$root"/.github/workflows/*.yml
    "$root"/.github/workflows/*.yaml
    "$root"/starter/github/*.yml
    "$root"/starter/github/*.yaml
  )
  shopt -u nullglob
  for file in "${files[@]}"; do
    [ -f "$file" ] || continue
    rel=${file#"$root"/}
    if ! json=$(yq --header-preprocess=false -o=json '.' "$file" 2>&1); then
      echo "$rel: cannot read workflow YAML (${json//$'\n'/ }); fix the YAML so the pipe check runs." >&2
      status=1
      continue
    fi
    if ! entries=$(jq -r '
      if type != "object" then error("top-level document is not a workflow object")
      elif (.jobs | type) != "object" then error("workflow jobs is not an object")
      else
        . as $wf
        | ($wf.defaults.run.shell // "") as $wfshell
        | ($wf.jobs | to_entries[])
        | .key as $job
        | .value as $j
        | ($j.defaults.run.shell // $wfshell // "") as $jshell
        | (($j["runs-on"] | tostring | ascii_downcase) | contains("windows")) as $windows
        | (($j.steps // []) | to_entries[])
        | .key as $index
        | .value as $s
        | select(($s.run | type) == "string")
        | ($s.shell // $jshell // "") as $shell
        | (($s.name // "") | tostring) as $name
        | (if ($name | length) > 0 then $name elif ($s.id // "") != "" then ($s.id | tostring) else "step \($index + 1)" end) as $step
        | [($job | tostring | @base64), ($step | @base64), ($shell | tostring | @base64), ($windows | tostring), ($s.run | @base64)]
        | join("|")
      end
    ' <<<"$json" 2>&1); then
      echo "$rel: cannot read workflow YAML (${entries//$'\n'/ }); fix the YAML so the pipe check runs." >&2
      status=1
      continue
    fi
    while IFS='|' read -r job_b64 step_b64 shell_b64 windows run_b64; do
      [ -n "$run_b64" ] || continue
      [ "$windows" = true ] && continue
      shell=$(printf '%s' "$shell_b64" | base64 -d)
      [ -z "$shell" ] || continue
      script=$(printf '%s' "$run_b64" | base64 -d)
      job=$(printf '%s' "$job_b64" | base64 -d)
      step=$(printf '%s' "$step_b64" | base64 -d)
      if ! ast=$(printf '%s\n' "$script" | sed -E 's/\$\{\{([^}]|\}[^}])*\}\}/word/g' | shfmt --to-json 2>&1); then
        echo "$rel: job '$job' step '$step' run script cannot be parsed as shell (${ast//$'\n'/ }); fix the script so the pipe check can read it." >&2
        status=1
        continue
      fi
      if jq -e '
        def lit: [.Parts[]? | select(.Type == "Lit") | .Value] | join("");
        def set_pf:
          .Type == "CallExpr"
          and ((.Args | length) >= 3)
          and ((.Args[0] | lit) == "set")
          and ([.Args[1:][] | lit] as $a
               | any(range(0; ($a | length) - 1);
                     ($a[.] | test("^-[^-]*o")) and ($a[. + 1] == "pipefail")));
        ([(.Stmts // [])[] | select(.Cmd | set_pf) | .Pos.Offset]) as $sets
        | any(.. | objects | select(.Type? == "BinaryCmd" and (.Op == "|" or .Op == "|&")) | .OpPos.Offset;
              . as $p | all($sets[]; . > $p))
      ' <<<"$ast" >/dev/null; then
        echo "$rel: job '$job' step '$step' pipes commands without pipefail, so a failed left side reads as success. GitHub's default bash -e has no pipefail; set 'shell: bash' on the step or 'defaults: run: shell: bash' in the job or workflow, which gives -eo pipefail." >&2
        status=1
      fi
    done <<<"$entries"
  done
  return "$status"
}
