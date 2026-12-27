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
      elif (.jobs | length) == 0 then error("workflow jobs is empty")
      else
        . as $wf
        | if ((($wf.defaults.run.shell | type) as $t | $t != "null" and $t != "string")) then error("workflow defaults shell is not a string") else . end
        | ($wf.defaults.run.shell // "") as $wfshell
        | ($wf.jobs | to_entries[])
        | .key as $job
        | .value as $j
        | if ($j | type) != "object" then error("job \($job) is not an object") else . end
        | if ((($j.defaults.run.shell | type) as $t | $t != "null" and $t != "string")) then error("job \($job) defaults shell is not a string") else . end
        | ($j.defaults.run.shell // $wfshell // "") as $jshell
        | (($j["runs-on"] | tostring | ascii_downcase) | contains("windows")) as $windows
        | if ($j | has("steps")) and (($j.steps | type) != "array") then error("job \($job) steps is not a list") else . end
        | (($j.steps // []) | to_entries[])
        | .key as $index
        | .value as $s
        | if ($s | type) != "object" then error("job \($job) step \($index + 1) is not an object") else . end
        | if ((($s.run | type) as $t | $t != "null" and $t != "string")) then error("job \($job) step \($index + 1) run is not a string") else . end
        | if ((($s.shell | type) as $t | $t != "null" and $t != "string")) then error("job \($job) step \($index + 1) shell is not a string") else . end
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
        def optargs:
          if length == 0 then []
          elif .[0] == "--" then []
          elif ((.[0] | test("^[-+][^-+]*o$")) and (length >= 2)) then [.[0], .[1]] + (.[2:] | optargs)
          elif (.[0] | test("^[-+]")) then [.[0]] + (.[1:] | optargs)
          else [] end;
        def set_on:
          .Type == "CallExpr"
          and ((.Args | length) >= 3)
          and ((.Args[0] | lit) == "set")
          and (([.Args[1:][] | lit] | optargs) as $a
               | any(range(0; ($a | length) - 1);
                     ($a[.] | test("^-[^-]*o")) and ($a[. + 1] == "pipefail")));
        def set_off:
          .Type == "CallExpr"
          and ((.Args | length) >= 3)
          and ((.Args[0] | lit) == "set")
          and (([.Args[1:][] | lit] | optargs) as $a
               | any(range(0; ($a | length) - 1);
                     ($a[.] | test("^\\+[^+]*o")) and ($a[. + 1] == "pipefail")));
        ([(.Stmts // [])[] | select(.Background != true) | select(.Cmd | set_on) | {offset: .Pos.Offset, on: true}]
         + [( .Stmts // [])[] | select(.Background != true) | select(.Cmd | set_off) | {offset: .Pos.Offset, on: false}]
         | sort_by(.offset)) as $toggles
        | any(.. | objects | select(.Type? == "BinaryCmd" and (.Op == "|" or .Op == "|&")) | .OpPos.Offset;
            . as $p
            | ([$toggles[] | select(.offset < $p)] | last | .on | not))
      ' <<<"$ast" >/dev/null; then
        echo "$rel: job '$job' step '$step' pipes commands without pipefail, so a failed left side reads as success. GitHub's default bash -e has no pipefail; set 'shell: bash' on the step or 'defaults: run: shell: bash' in the job or workflow, which gives -eo pipefail." >&2
        status=1
      fi
    done <<<"$entries"
  done
  return "$status"
}
