entity:
let
  nodes = builtins.filter (n: n.isNamed or false) (entity.aspects or [ ]);
  isNeed = id: byId ? ${id} && (byId.${id}.meta or { }) ? need;
  needNodes = builtins.filter (n: isNeed n.identity) nodes;
  byId = builtins.listToAttrs (
    map (n: {
      name = n.identity;
      value = n;
    }) nodes
  );
  leaf =
    id:
    let
      m = builtins.match ".*/([^/]+)" id;
    in
    if m == null then id else builtins.head m;
  pathParent =
    id:
    let
      m = builtins.match "(.*)/[^/]+" id;
    in
    if m == null then [ ] else [ (builtins.head m) ];
  includedBy =
    id:
    map (p: p.identity) (
      builtins.filter (p: builtins.elem (leaf id) (map (c: c.name or null) (children p))) needNodes
    );
  children =
    p:
    let
      found = p.includes or [ ];
    in
    if builtins.isList found then builtins.filter builtins.isAttrs found else [ ];
  parents = id: pathParent id ++ includedBy id;

  nearest =
    depth: ids:
    if ids == [ ] || depth > 16 then
      null
    else
      let
        found = builtins.filter isNeed ids;
      in
      if found != [ ] then builtins.head found else nearest (depth + 1) (builtins.concatMap parents ids);
  need =
    n:
    let
      declared = n.meta.need;
      full = if builtins.isString declared then { experience = declared; } else declared;
    in
    {
      partOf =
        let
          found = nearest 0 (parents n.identity);
          up = pathParent n.identity;
        in
        if found != null then
          found
        else if up != [ ] then
          builtins.head up
        else
          null;
    }
    // full;
in
builtins.listToAttrs (
  map (n: {
    name = n.identity;
    value = need n;
  }) needNodes
)
