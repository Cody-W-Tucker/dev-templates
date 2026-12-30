{ needsModule }:
let
  day = date: builtins.replaceStrings [ "-" ] [ "" ] (builtins.substring 0 10 date);
  warn = builtins.warn or (message: builtins.trace "warning: ${message}");
  due = today: reviewBy: builtins.substring 0 8 (day today) >= day reviewBy;
  sentence = text: if builtins.match ".*[.!?]" text == null then "${text}." else text;
  joined = builtins.concatStringsSep ", ";
  div4 = "(0[048]|1[26]|2[048]|3[26]|4[048]|5[26]|6[048]|7[26]|8[048]|9[26])";
  div4Nonzero = "(0[48]|1[26]|2[048]|3[26]|4[048]|5[26]|6[048]|7[26]|8[048]|9[26])";
  reviewByPattern = "([0-9]{4}-((0[13578]|1[02])-(0[1-9]|[12][0-9]|3[01])|(0[469]|11)-(0[1-9]|[12][0-9]|30)|02-(0[1-9]|1[0-9]|2[0-8]))|([0-9]{2}${div4Nonzero}|${div4}00)-02-29)";

  repoPath =
    file:
    let
      inRepo = builtins.match "/nix/store/[^/]*-source/(.*)" (toString file);
    in
    if inRepo == null then toString file else builtins.head inRepo;

  orderedUnique =
    list:
    let
      indexed = builtins.genList (i: {
        index = i;
        file = builtins.elemAt list i;
      }) (builtins.length list);
      first = builtins.zipAttrsWith (_: builtins.head) (
        map (entry: { ${entry.file} = entry.index; }) indexed
      );
    in
    map (entry: entry.file) (builtins.filter (entry: entry.index == first.${entry.file}) indexed);

  sites =
    {
      files ? [ ],
      ...
    }:
    declaredIn: orderedUnique (declaredIn ++ map repoPath files);

  messages =
    needs: name: w: where:
    let
      kept = w.keeps or null;
      need = needs.${kept} or null;
      drive =
        if kept == null then
          "drive the scenario that broke to record that it no longer does"
        else
          "drive the need `${kept}`${
            if need == null then "" else " (${sentence need.experience})"
          } to record that its user still has it";
      head = "Workaround `${name}`" + (if where == [ ] then "" else " (${joined where})");
      broke = if (w.breaks or null) == null then "" else " Without it: ${sentence w.breaks}";
      context = "${broke} Reason: ${sentence w.reason} Upstream: ${w.upstream}";
      undo =
        if (w.undo or null) == null then
          "revert the change it makes in ${if where == [ ] then "its files" else joined where}"
        else
          w.undo;
      steps = "${sentence undo} Then delete its `${name}` entry and ${drive}.";
    in
    {
      obsolete = "${head} is no longer needed: its obsolete check is true. Remove it: ${steps}${context}";
      due = "${head} passed its review date ${w.reviewBy}. Check upstream. If it is fixed, remove it: ${steps} If not, set a new reviewBy and add what you learned to its reason.${context}";
      fixed = "${head} no longer reproduces its breakage, so upstream fixed it. Remove it: ${steps}${context}";
      undeclared = "${head} keeps the need `${kept}`, which no `playbook.needs` entry declares. Declare it beside the code that serves it, with the experience its user relies on, or name the need it does keep.";
    };

  review =
    needs: today: name: w: where:
    let
      say = messages needs name w where;
      kept = w.keeps or null;
    in
    (
      if w.obsolete or false then
        [ say.obsolete ]
      else if due today w.reviewBy then
        [ say.due ]
      else
        [ ]
    )
    ++ (if needs != null && kept != null && !(needs ? ${kept}) then [ say.undeclared ] else [ ]);

  entryOptions =
    lib:
    let
      inherit (lib) mkOption types;
    in
    {
      today = mkOption {
        type = types.strMatching "[0-9]{4}-?[0-9]{2}-?[0-9]{2}.*";
        description = "The date workarounds are reviewed against. Set it to the flake's own `self.lastModifiedDate`, so one commit always gives the same warnings.";
      };
      workarounds = mkOption {
        description = "Temporary workarounds. Each warns, with everything needed to remove it, once it is obsolete or past its review date.";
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
                type = types.strMatching reviewByPattern;
                description = "A concrete date; from then on every build warns until the workaround is removed or reviewed again.";
              };
              breaks = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "What a person or a consumer sees go wrong without the workaround, in their terms. It is what the probe reproduces and what the removal steps drive: the need it `keeps`, or the scenario that broke when it keeps none.";
              };
              undo = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "The exact edit that removes the workaround once it is no longer needed, naming what to delete or restore in which file. Every warning about the workaround repeats it.";
              };
              files = mkOption {
                type = types.listOf (types.either types.path types.str);
                default = [ ];
                description = "Files the workaround changes besides the one that declares the entry, such as a script or a source file in another language; repository paths or Nix paths.";
              };
              keeps = mkOption {
                type = types.nullOr types.str;
                default = null;
                description = "The `playbook.needs` entry this workaround keeps met. Its removal steps drive that need's experience instead of a scenario nobody named.";
              };
              probe = mkOption {
                type = types.nullOr types.package;
                default = null;
                description = "A program that reproduces `breaks` without the workaround: it exits 0 while it still breaks and 1 once it no longer does. Its check fails with the removal steps when it exits 1.";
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

  probeCheck =
    pkgs: needs: name: w: where:
    pkgs.runCommandLocal "workaround-${name}" { } ''
      bash ${./workaround-probe.sh} ${
        pkgs.lib.escapeShellArgs [
          name
          (messages needs name w where).fixed
          (if w.probe ? meta.mainProgram then pkgs.lib.getExe w.probe else toString w.probe)
        ]
      }
      touch "$out"
    '';

  module =
    {
      config,
      lib,
      options,
      ...
    }:
    let
      locations = builtins.zipAttrsWith (_: lib.concatLists) (
        map (def: builtins.mapAttrs (_: _: [ (repoPath def.file) ]) def.value) (
          builtins.filter (
            def: lib.isAttrs def.value && !(def.value ? _type)
          ) options.playbook.workarounds.definitionsWithLocations
        )
      );
    in
    {
      imports = [ needsModule ];

      options.playbook = entryOptions lib // {
        workaroundSites = lib.mkOption {
          type = lib.types.attrsOf (lib.types.listOf lib.types.str);
          internal = true;
          readOnly = true;
          description = "Every file each workaround touches: where its entry is declared, then its `files`.";
        };
      };

      config.playbook.workaroundSites = lib.mapAttrs (
        name: w: sites w (locations.${name} or [ ])
      ) config.playbook.workarounds;

      config.warnings = lib.concatLists (
        lib.mapAttrsToList (
          name: w:
          review config.playbook.needs config.playbook.today name w config.playbook.workaroundSites.${name}
        ) config.playbook.workarounds
      );
    };

  workaround =
    {
      name,
      today,
      ...
    }@w:
    value:
    if builtins.match reviewByPattern w.reviewBy == null then
      throw "Workaround `${name}` has reviewBy `${w.reviewBy}`; use a date such as 2027-01-31."
    else
      builtins.foldl' (v: message: warn message v) value (review null today name w (sites w [ ]));

  workaroundChecks =
    {
      pkgs,
      today,
      workarounds ? { },
      needs ? { },
    }:
    let
      inherit (pkgs) lib;
      evaluated =
        (lib.evalModules {
          modules = [
            needsModule
            { options.playbook = entryOptions lib; }
            { playbook = { inherit today workarounds needs; }; }
          ];
        }).config.playbook;
      declared = evaluated.workarounds;
      where = lib.mapAttrs (_: w: sites w [ ]) declared;
      warnings = lib.concatLists (
        lib.mapAttrsToList (name: w: review evaluated.needs today name w where.${name}) declared
      );
    in
    {
      workarounds = builtins.foldl' (v: message: warn message v) (pkgs.runCommandLocal
        "playbook-workarounds"
        { }
        ''
          touch "$out"
        ''
      ) warnings;
    }
    // lib.mapAttrs' (
      name: w:
      lib.nameValuePair "workaround-${name}" (probeCheck pkgs evaluated.needs name w where.${name})
    ) (lib.filterAttrs (_: w: w.probe != null) declared);

  workaroundProbes =
    configurations:
    let
      declared =
        host:
        let
          inherit (host) config;
          pkgs = host.pkgs or host._module.args.pkgs;
          scoped =
            playbook:
            builtins.mapAttrs (name: w: {
              inherit (w) probe;
              check = probeCheck pkgs (playbook.needs or { }) name w (playbook.workaroundSites.${name} or [ ]);
            }) (playbook.workarounds or { });
        in
        [ (scoped (config.playbook or { })) ]
        ++ map (user: scoped (user.playbook or { })) (
          builtins.attrValues (config.home-manager.users or { })
        );
      withProbes = builtins.zipAttrsWith (
        name: entries:
        let
          first = builtins.head entries;
        in
        if builtins.all (entry: entry.probe == first.probe) entries then
          first
        else
          throw "workaround `${name}` is declared with different probes; give each workaround a unique name per host and user"
      ) (builtins.concatMap declared (builtins.attrValues configurations));
    in
    builtins.listToAttrs (
      map (name: {
        name = "workaround-${name}";
        value = withProbes.${name}.check;
      }) (builtins.filter (name: withProbes.${name}.probe != null) (builtins.attrNames withProbes))
    );
in
{
  inherit
    module
    workaround
    workaroundChecks
    workaroundProbes
    ;
}
