delivery_lines() {
  awk '
    function record(pos,   i, idx, ln) {
      idx = 1
      for (i = 2; i <= seg_n; i++) {
        if (seg_start[i] <= pos) idx = i
        else break
      }
      ln = seg_line[idx]
      if (!(ln in seen)) {
        seen[ln] = 1
        order[++count] = ln
        line_text[ln] = seg_text[idx]
      }
    }
    function flush(   off, tail, a, b, s, len, alen, blen, cond, i) {
      if (buf != "") {
        cond = match(buf, /when you [a-z]+ (a|the) change for the person/) ? RSTART : 0
        off = 1
        while (off <= length(buf)) {
          tail = substr(buf, off)
          a = match(tail, /(^|[^a-z-])project (start|ship|finish|remove)([^a-z-]|$)/) ? off + RSTART - 1 : 0
          alen = a ? RLENGTH : 0
          b = match(tail, /before (submission|submitting|shipping|you ship|merging)/) ? off + RSTART - 1 : 0
          blen = b ? RLENGTH : 0
          if (!a && !b) break
          if (b && (!a || b < a)) { s = b; len = blen } else { s = a; len = alen }
          if (!(cond && cond < s)) record(s)
          off = len > 0 ? s + len : s + 1
        }
        for (i = 1; i <= count; i++) printf "%d\t%s\n", order[i], substr(line_text[order[i]], 1, 160)
      }
      buf = ""
      seg_n = 0
      count = 0
      delete seen
      delete order
      delete line_text
    }
    BEGIN { buf = ""; seg_n = 0; count = 0; in_code = 0 }
    /^[[:space:]]*(```|~~~)/ { flush(); in_code = !in_code; next }
    in_code { next }
    /^[[:space:]]*$/ || /^[[:space:]]{0,3}#{1,6}([[:space:]]|$)/ { flush(); next }
    /^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]+/ { flush() }
    {
      seg_n++
      seg_start[seg_n] = buf == "" ? 1 : length(buf) + 1
      seg_line[seg_n] = FNR
      seg_text[seg_n] = $0
      buf = buf == "" ? tolower($0) : buf " " tolower($0)
    }
    END { flush() }
  ' "$1"
}
