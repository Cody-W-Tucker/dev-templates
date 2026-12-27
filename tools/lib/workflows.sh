workflow_script_has_pipe() {
  awk '
function flush_word(   iskw, was_cmd) {
  if (word == "") return
  was_cmd = cmd_pos
  iskw = 0
  if (case_depth > 0 && word == "esac") {
    case_depth--
    iskw = 1
    cmd_pos = 1
  } else if (case_depth > 0 && case_state[case_depth] == 0 && word == "in") {
    case_state[case_depth] = 1
    iskw = 1
    cmd_pos = 1
  } else if (cmd_pos && (case_depth == 0 || case_state[case_depth] != 1) && word == "case") {
    case_depth++
    case_state[case_depth] = 0
    iskw = 1
    cmd_pos = 0
  } else if (word == "then" || word == "do" || word == "else" || word == "elif" || word == "while" || word == "until" || word == "if" || word == "!" || word == "{") {
    iskw = 1
    cmd_pos = 1
  }
  if (set_cmd) {
    if (word == "pipefail" && set_prev_opt) pipefail = (set_prev_sign == "-")
    if (word ~ /^[-+][^-+]*o/) { set_prev_opt = 1; set_prev_sign = substr(word, 1, 1) }
    else set_prev_opt = 0
  } else if (cmd_pos && word == "set") {
    set_cmd = 1
    set_prev_opt = 0
    set_prev_sign = "-"
    iskw = 1
    cmd_pos = 0
  }
  if (!iskw) cmd_pos = 0
  if (word == "function" && was_cmd) func_kw = 1
  seg_candidate = 0
  expect_func_body = 0
  word = ""
}
function reset_cmd() {
  flush_word()
  set_cmd = 0
  set_prev_opt = 0
  seg_candidate = 0
  expect_func_body = 0
  func_kw = 0
}
function push_pf() {
  pf_top++
  pf_saved[pf_top] = pipefail
}
function pop_pf() {
  if (pf_top > 0) { pipefail = pf_saved[pf_top]; pf_top-- }
}
function push_paren(kind, isfunc) {
  paren_top++
  paren_kind[paren_top] = kind
  paren_func[paren_top] = isfunc ? 1 : 0
  push_pf()
}
function pop_paren(   kind) {
  kind = paren_kind[paren_top]
  paren_top--
  pop_pf()
  return kind
}
function note_pipe() {
  if ((case_depth == 0 || case_state[case_depth] != 1) && !pipefail) unguarded = 1
}
function commit_pending() {
  while (brace_top > 0 && brace_mode[brace_top] == "closed") brace_top--
}
function pipe_decide() {
  while (brace_top > 0 && brace_mode[brace_top] == "closed") { pipefail = brace_saved[brace_top]; brace_top-- }
}
function process(line,   i, n, c, d, prev, delim, strip, q, prev_word, nxt, isfunc, ff, pkind, cand, fbody, fkw, was_cmd2, realpipe) {
  n = length(line)
  i = 1
  while (i <= n) {
    c = substr(line, i, 1)
    if (sq) {
      if (c == "\047") sq = 0
      i++
      continue
    }
    if (ansi) {
      if (c == "\\") { i += 2; continue }
      if (c == "\047") ansi = 0
      i++
      continue
    }
    if (dq) {
      if (c == "\\") { i += 2; continue }
      if (c == "`") { dq = 0; bt = 1; bt_dq = 1; push_pf(); cmd_pos = 1; i++; continue }
      if (c == "$" && substr(line, i + 1, 1) == "(") {
        if (substr(line, i + 2, 1) == "(") { dq = 0; arith = 1; arith_dq = 1; i += 3; continue }
        dq = 0; push_paren("dq", 0); cmd_pos = 1; i += 2; continue
      }
      if (c == "\"") dq = 0
      i++
      continue
    }
    if (c == "\047") { flush_word(); sq = 1; cmd_pos = 0; i++; continue }
    if (c == "\"") { flush_word(); dq = 1; cmd_pos = 0; i++; continue }
    if (c == "$" && substr(line, i + 1, 1) == "\047") { flush_word(); ansi = 1; cmd_pos = 0; i += 2; continue }
    if (c == "\\") { flush_word(); cmd_pos = 0; i += 2; continue }
    if (c == "`") {
      flush_word()
      if (bt) { bt = 0; pop_pf(); commit_pending(); if (bt_dq) { dq = 1; bt_dq = 0 }; cmd_pos = 0 }
      else { bt = 1; bt_dq = 0; push_pf(); cmd_pos = 1 }
      i++
      continue
    }
    if (c == "#") {
      prev = i > 1 ? substr(line, i - 1, 1) : " "
      if (prev ~ /[ \t;|&(){}]/) { flush_word(); break }
    }
    if (c == " " || c == "\t") { flush_word(); i++; continue }
    if (substr(line, i, 2) == "[[" && cond == 0 && (case_depth == 0 || case_state[case_depth] != 1)) {
      reset_cmd(); cond = 1; i += 2; continue
    }
    if (cond) {
      if (substr(line, i, 2) == "]]") { cond = 0; i += 2; continue }
      i++
      continue
    }
    if (arith > 0) {
      if (substr(line, i, 2) == "((") { arith++; i += 2; continue }
      if (substr(line, i, 2) == "))") { arith--; if (arith == 0 && arith_dq) { dq = 1; arith_dq = 0 }; i += 2; continue }
      i++
      continue
    }
    if (c == "(" && substr(line, i + 1, 1) == "(") {
      reset_cmd(); arith = 1; i += 2; continue
    }
    if (c == "<" && substr(line, i, 2) == "<<") {
      if (substr(line, i, 3) == "<<<") { reset_cmd(); i += 3; continue }
      reset_cmd()
      i += 2
      strip = 0
      if (substr(line, i, 1) == "-") { strip = 1; i++ }
      while (substr(line, i, 1) ~ /[ \t]/) i++
      delim = ""
      while (i <= n) {
        d = substr(line, i, 1)
        if (d ~ /[ \t;|&()<>]/) break
        if (d == "\047" || d == "\"") {
          q = d; i++
          while (i <= n && substr(line, i, 1) != q) { delim = delim substr(line, i, 1); i++ }
          i++
        } else if (d == "\\") {
          i++
          delim = delim substr(line, i, 1)
          i++
        } else {
          delim = delim d
          i++
        }
      }
      if (delim != "") { hd_end++; hd_delim[hd_end] = delim; hd_strip[hd_end] = strip }
      continue
    }
    if (c == "|") {
      if (substr(line, i, 2) == "||") {
        commit_pending()
        reset_cmd()
        cmd_pos = 1
        i += 2
        continue
      }
      if (substr(line, i, 2) == "|&") {
        pipe_decide()
        note_pipe()
        reset_cmd()
        seg_candidate = 1
        cmd_pos = 1
        i += 2
        continue
      }
      realpipe = (i == 1 || substr(line, i - 1, 1) != ">")
      if (realpipe) { pipe_decide(); note_pipe() }
      reset_cmd()
      if (realpipe) seg_candidate = 1
      cmd_pos = 1
      i++
      continue
    }
    if (c == "&") {
      if (i > 1 && substr(line, i - 1, 1) == ">") { word = word c; i++; continue }
      if (substr(line, i, 2) == "&>") { word = word c substr(line, i + 1, 1); i += 2; continue }
      if (substr(line, i, 2) == "&&") { commit_pending(); i += 2 }
      else { pipe_decide(); i++ }
      reset_cmd()
      cmd_pos = 1
      continue
    }
    if (c == ";") {
      commit_pending()
      if (substr(line, i, 2) == ";;") {
        i += 2
        if (case_depth > 0) case_state[case_depth] = 1
      } else {
        i++
      }
      reset_cmd()
      cmd_pos = 1
      continue
    }
    if (c == ")" && case_depth > 0 && case_state[case_depth] == 1) {
      flush_word()
      case_state[case_depth] = 2
      cmd_pos = 1
      i++
      continue
    }
    if (c == "(") {
      isfunc = (cmd_pos && word ~ /^[A-Za-z_][A-Za-z0-9_]*$/)
      flush_word()
      expect_func_body = 0
      if (!(case_depth > 0 && case_state[case_depth] == 1)) push_paren("gen", isfunc)
      cmd_pos = 1
      i++
      continue
    }
    if (c == ")") {
      flush_word()
      if (paren_top > 0) {
        ff = paren_func[paren_top]
        pkind = pop_paren()
        commit_pending()
        if (pkind == "dq") { dq = 1; cmd_pos = 0; i++; continue }
        if (ff) expect_func_body = 1
      }
      cmd_pos = 1
      i++
      continue
    }
    if (c == "{") {
      was_cmd2 = cmd_pos
      prev_word = word
      cand = seg_candidate
      fbody = expect_func_body
      fkw = func_kw
      flush_word()
      nxt = substr(line, i + 1, 1)
      if ((was_cmd2 || fbody || fkw || cand) && !(prev_word ~ /\$$/) && (nxt == "" || nxt ~ /[ \t;|&]/)) {
        brace_top++
        brace_saved[brace_top] = pipefail
        brace_mode[brace_top] = (fbody || fkw || cand) ? "scope" : "maybe"
      } else {
        brace_ignore++
      }
      expect_func_body = 0
      func_kw = 0
      seg_candidate = 0
      cmd_pos = 1
      i++
      continue
    }
    if (c == "}") {
      flush_word()
      if (brace_ignore > 0) brace_ignore--
      else if (brace_top > 0) {
        commit_pending()
        if (brace_top > 0) {
          if (brace_mode[brace_top] == "scope") { pipefail = brace_saved[brace_top]; brace_top-- }
          else brace_mode[brace_top] = "closed"
        }
      }
      cmd_pos = 1
      i++
      continue
    }
    word = word c
    i++
  }
  flush_word()
  commit_pending()
  set_cmd = 0
  set_prev_opt = 0
  cmd_pos = 1
}
BEGIN {
  pending = ""
  hd_start = 1
  hd_end = 0
  case_depth = 0
  arith = 0
  cond = 0
  sq = 0
  dq = 0
  ansi = 0
  bt = 0
  bt_dq = 0
  arith_dq = 0
  unguarded = 0
  pipefail = 0
  pf_top = 0
  paren_top = 0
  brace_top = 0
  brace_ignore = 0
  seg_candidate = 0
  expect_func_body = 0
  func_kw = 0
  set_cmd = 0
  set_prev_opt = 0
  set_prev_sign = "-"
  cmd_pos = 1
}
{
  line = $0
  sub(/\r$/, "", line)
  if (hd_start <= hd_end) {
    cmp = line
    if (hd_strip[hd_start]) sub(/^\t+/, "", cmp)
    if (cmp == hd_delim[hd_start]) hd_start++
    next
  }
  if (pending != "") line = pending line
  n = length(line)
  bs = 0
  j = n
  while (j > 0 && substr(line, j, 1) == "\\") { bs++; j-- }
  if (bs % 2 == 1) { pending = substr(line, 1, n - 1); next }
  pending = ""
  process(line)
}
END {
  if (pending != "") process(pending)
  print unguarded ? 1 : 0
}
' <<<"$1"
}
playbook_check_workflows() {
  local root rel file json entries job_b64 step_b64 shell_b64 windows run_b64
  local job step shell script status=0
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
      (. as $wf
      | ($wf.jobs) as $jobs
      | ($wf.defaults.run.shell // "") as $wfshell
      | $jobs | to_entries[]
      | .key as $job
      | .value as $j
      | (($j.defaults.run.shell // $wfshell) // "") as $jshell
      | (($j["runs-on"] // "") | tostring | ascii_downcase) as $runs
      | (($j.strategy.matrix // {}) | tostring | ascii_downcase) as $matrix
      | (($runs | contains("windows")) or (($runs | contains("${{")) and ($matrix | contains("windows")) and (($matrix | test("ubuntu|macos|linux")) | not))) as $windows
      | (($j.steps // []) | to_entries[]) | .key as $index | .value as $s
      | select(($s.run | type) == "string")
      | ($s.shell // $jshell // "") as $shell
      | (($s.name // "") | tostring) as $name
      | (if ($name | length) > 0 then $name elif ($s.id // "") != "" then ($s.id | tostring) else "step \($index + 1)" end) as $step
      | [($job | tostring | @base64), ($step | @base64), ($shell | tostring | @base64), ($windows | tostring), ($s.run | @base64)]
      | join("|"))
      end
    ' <<<"$json" 2>&1); then
      echo "$rel: cannot read workflow YAML (${entries//$'\n'/ }); fix the YAML so the pipe check runs." >&2
      status=1
      continue
    fi
    while IFS='|' read -r job_b64 step_b64 shell_b64 windows run_b64; do
      [ -n "$run_b64" ] || continue
      shell=$(printf '%s' "$shell_b64" | base64 -d)
      [ -z "$shell" ] || continue
      [ "$windows" = true ] && continue
      script=$(printf '%s' "$run_b64" | base64 -d)
      if [ "$(workflow_script_has_pipe "$script")" = 1 ]; then
        job=$(printf '%s' "$job_b64" | base64 -d)
        step=$(printf '%s' "$step_b64" | base64 -d)
        echo "$rel: job '$job' step '$step' pipes commands without pipefail, so a failed left side reads as success. GitHub's default bash -e has no pipefail; set 'shell: bash' on the step or 'defaults: run: shell: bash' in the job or workflow, which gives -eo pipefail." >&2
        status=1
      fi
    done <<<"$entries"
  done
  return "$status"
}
