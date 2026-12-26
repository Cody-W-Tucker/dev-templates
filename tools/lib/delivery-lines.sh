delivery_lines() {
  awk '
    function flush(   i) {
      for (i = 1; i <= n; i++)
        if (!covered[i]) printf "%d\t%s\n", hit[i], substr(text[i], 1, 160)
      n = 0
      conditioned = 0
    }
    BEGIN { n = 0; conditioned = 0; in_code = 0 }
    /^[[:space:]]*(```|~~~)/ { flush(); in_code = !in_code; next }
    in_code { next }
    /^[[:space:]]*$/ || /^#/ { flush(); next }
    /^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]+/ { flush() }
    {
      line = tolower($0)
      cond = match(line, /when you [a-z]+ (a|the) change for the person/) ? RSTART : 0
      first = match(line, /(^|[^a-z-])project (start|ship|finish|remove)([^a-z-]|$)/) ? RSTART : 0
      second = match(line, /before (submission|submitting|shipping|you ship|merging)/) ? RSTART : 0
      hit_pos = first && second ? (first < second ? first : second) : (first ? first : second)
      if (hit_pos) {
        n++
        hit[n] = FNR
        text[n] = $0
        covered[n] = conditioned || (cond && cond < hit_pos)
      }
      if (cond) conditioned = 1
    }
    END { flush() }
  ' "$1"
}
