shared_prose_matches() {
  LC_ALL=C awk '
    function norm(s) {
      s = tolower(s)
      gsub(/[[:space:]]+/, " ", s)
      sub(/^ /, "", s)
      sub(/ $/, "", s)
      return s
    }
    function flush(   key, words) {
      if (buf == "") return
      key = norm(buf)
      buf = ""
      if (length(key) < 20 || split(key, words, " ") < 4) return
      if (phase == 1) shared[key] = 1
      else if (key in shared) {
        count++
        lines = count == 1 ? first : lines ", " first
      }
    }
    BEGIN { phase = 0; in_code = 0; count = 0; lines = "" }
    {
      if (ARGIND != phase) { flush(); phase = ARGIND; in_code = 0 }
      line = $0
      sub(/\r$/, "", line)
      if (line ~ /^[[:space:]]*(```|~~~)/) { flush(); in_code = !in_code; next }
      if (in_code) next
      if (line ~ /^[[:space:]]*$/ || line ~ /^[[:space:]]{0,3}#{1,6}[[:space:]]/ || line ~ /^[[:space:]]*([-*_][[:space:]]*){3,}$/) { flush(); next }
      if (line ~ /^[[:space:]]*>/) sub(/^[[:space:]]*>+[[:space:]]*/, "", line)
      if (line ~ /^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]+/) {
        flush()
        sub(/^[[:space:]]*([-*+]|[0-9]+[.)])[[:space:]]+/, "", line)
      }
      if (buf == "") { buf = line; first = FNR } else buf = buf " " line
    }
    END { flush(); printf "%d\t%s\n", count, lines }
  ' "$1" "$2"
}
