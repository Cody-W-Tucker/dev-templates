delivery_lines() {
  awk '
    function flush(   i) {
      if (!conditioned)
        for (i = 1; i <= n; i++) printf "%d\t%s\n", hit[i], substr(text[i], 1, 160)
      n = 0
      conditioned = 0
    }
    BEGIN { n = 0; conditioned = 0; in_code = 0 }
    /^[[:space:]]*(```|~~~)/ { in_code = !in_code; next }
    in_code { next }
    /^[[:space:]]*$/ || /^#/ { flush(); next }
    {
      line = tolower($0)
      if (line ~ /when you [a-z]+ (a|the) change for the person/) conditioned = 1
      if (line ~ /(^|[^a-z-])project (start|ship|finish|remove)([^a-z-]|$)/ || line ~ /before (submission|submitting|shipping|you ship|merging)/) {
        n++
        hit[n] = FNR
        text[n] = $0
      }
    }
    END { flush() }
  ' "$1"
}
