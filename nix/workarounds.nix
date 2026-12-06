let
  day = date: builtins.replaceStrings [ "-" ] [ "" ] (builtins.substring 0 10 date);
  warn = builtins.warn or (message: builtins.trace "warning: ${message}");
  due = today: reviewBy: builtins.substring 0 8 (day today) >= day reviewBy;

  review =
    {
      label,
      reason,
      upstream,
      reviewBy,
      today,
      obsolete ? false,
    }:
    let
      head = "${label}: ${reason} (${upstream})";
    in
    if obsolete then
      [ "${head} is obsolete. Remove it and its entry." ]
    else if due today reviewBy then
      [
        "${head} passed its review date ${reviewBy}. Check upstream, then remove it or set a new reviewBy."
      ]
    else
      [ ];

  module =
    {
      config,
      lib,
      options,
      ...
    }:
    let
      inherit (lib) mkOption types;
      repoPath =
        file:
        let
          inRepo = builtins.match "/nix/store/[^/]*-source/(.*)" file;
        in
        if inRepo == null then file else lib.head inRepo;
      locations = lib.foldl' (
        acc: def:
        acc
        // lib.optionalAttrs (lib.isAttrs def.value && !(def.value ? _type)) (
          lib.genAttrs (lib.attrNames def.value) (_: repoPath def.file)
        )
      ) { } options.playbook.workarounds.definitionsWithLocations;
    in
    {
      options.playbook = {
        today = mkOption {
          type = types.strMatching "[0-9]{4}-?[0-9]{2}-?[0-9]{2}.*";
          description = "The date workarounds are reviewed against. Set it to the flake's own `self.lastModifiedDate`, so one commit always gives the same warnings.";
        };
        workarounds = mkOption {
          description = "Temporary workarounds, each declared beside the code it changes. Every build warns about one that is obsolete or past its review date.";
          default = { };
          type = types.attrsOf (
            types.submodule {
              options = {
                reason = mkOption {
                  type = types.str;
                  description = "What is broken upstream, and the binding or option the workaround sits on.";
                };
                upstream = mkOption {
                  type = types.str;
                  description = "The issue, pull request or commit that tracks the upstream fix.";
                };
                reviewBy = mkOption {
                  type = types.strMatching "[0-9]{4}-[0-9]{2}-[0-9]{2}";
                  description = "A concrete date; from then on every build warns until the workaround is removed or reviewed again.";
                };
                obsolete = mkOption {
                  type = types.bool;
                  default = false;
                  description = "True once the workaround is no longer needed, observed from what its consumer actually uses; for a package replacement, from the replaced package, not the replacement.";
                };
              };
            }
          );
        };
      };

      config.warnings = lib.concatLists (
        lib.mapAttrsToList (
          name: w:
          review {
            label = "Workaround `${name}` in ${locations.${name} or "an unknown file"}";
            inherit (w)
              reason
              upstream
              reviewBy
              obsolete
              ;
            inherit (config.playbook) today;
          }
        ) config.playbook.workarounds
      );
    };

  workaround =
    {
      name,
      reason,
      upstream,
      reviewBy,
      today,
      obsolete ? false,
    }:
    value:
    builtins.foldl' (v: message: warn message v) value (review {
      label = "Workaround `${name}`";
      inherit
        reason
        upstream
        reviewBy
        today
        obsolete
        ;
    });
in
{
  inherit module workaround;
}
