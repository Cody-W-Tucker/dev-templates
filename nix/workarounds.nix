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
                breaks = mkOption {
                  type = types.nullOr types.str;
                  default = null;
                  description = "What a person or a consumer sees go wrong without the workaround, in their terms. It is what the probe reproduces.";
                };
                probe = mkOption {
                  type = types.nullOr types.package;
                  default = null;
                  description = "A derivation that builds only while the breakage still reproduces without the workaround, made with `lib.workaroundProbe`; `lib.workaroundProbes` turns every probe into a flake check, so the check fails once upstream fixed it.";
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
  workaroundProbe =
    {
      pkgs,
      name,
      breaks,
      reproduce,
    }:
    pkgs.runCommandLocal "workaround-${name}-probe" { } ''
      bash ${./workaround-probe.sh} ${
        pkgs.lib.escapeShellArgs [
          name
          breaks
          (if reproduce ? meta.mainProgram then pkgs.lib.getExe reproduce else toString reproduce)
        ]
      }
      touch "$out"
    '';

  workaroundProbes =
    configurations:
    let
      mergeChecks =
        acc: set:
        builtins.foldl' (
          a: name:
          if builtins.hasAttr name a then
            if a.${name} == set.${name} then
              a
            else
              throw "workaround probe `${name}` is declared with different probes; give each workaround a unique name per host and user"
          else
            a // { ${name} = set.${name}; }
        ) acc (builtins.attrNames set);
      entries =
        config:
        let
          sets = [
            (config.playbook.workarounds or { })
          ]
          ++ map (user: user.playbook.workarounds or { }) (
            builtins.attrValues (config.home-manager.users or { })
          );
        in
        builtins.foldl' (
          acc: set:
          builtins.foldl' (
            a: name:
            if builtins.hasAttr name a then
              if (a.${name}.probe or null) == (set.${name}.probe or null) then
                a
              else
                throw "workaround `${name}` is declared with different probes; give each workaround a unique name per host and user"
            else
              a // { ${name} = set.${name}; }
          ) acc (builtins.attrNames set)
        ) { } sets;
      probes =
        config:
        let
          declared = entries config;
        in
        builtins.listToAttrs (
          map (name: {
            name = "workaround-${name}";
            value = declared.${name}.probe;
          }) (builtins.filter (name: declared.${name}.probe != null) (builtins.attrNames declared))
        );
    in
    builtins.foldl' (acc: host: mergeChecks acc (probes host.config)) { } (
      builtins.attrValues configurations
    );
in
{
  inherit
    module
    workaround
    workaroundProbe
    workaroundProbes
    ;
}
