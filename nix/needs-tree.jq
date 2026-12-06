def indent($d): [range($d)] | map("  ") | join("");

(add // [])
| (group_by(.name)
    | map({
        name: .[0].name,
        experience: .[0].experience,
        partOf: (map(.partOf) | map(select(. != null)) | first),
        roots: [.[] | .host as $h | .roots[] | "\($h): \(.)"]
      })) as $needs
| ($needs | map({key: .name, value: .}) | from_entries) as $by
| def show($n; $d):
    $by[$n] as $x
    | (indent($d) + "\($x.name): \($x.experience)"),
      ($x.roots[] | indent($d + 1) + "- " + .),
      ($needs[] | select(.partOf == $n) | .name) as $c | show($c; $d + 1);
  if $top == "" then
    ($needs[] | select(.partOf == null or $by[.partOf] == null) | .name) as $t | show($t; 0)
  elif $by[$top] != null then
    show($top; 0)
  else
    "No need is named \($top). playbook-roots needs lists them all."
  end
