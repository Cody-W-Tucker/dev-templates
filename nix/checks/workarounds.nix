{ pkgs, ... }:
let
  inherit (pkgs) lib;
  inherit (import ../workarounds.nix) module workaround;
  entry = {
    reason = "r";
    upstream = "u";
  };
  warnings =
    (lib.evalModules {
      modules = [
        module
        { options.warnings = lib.mkOption { type = lib.types.listOf lib.types.str; }; }
        {
          _file = "/nix/store/00000000000000000000000000000000-source/modules/demo.nix";
          playbook = {
            today = "20261205093000";
            workarounds = {
              due = entry // {
                reviewBy = "2026-12-05";
              };
              pending = entry // {
                reviewBy = "2026-12-06";
              };
              gone = entry // {
                reviewBy = "2027-01-01";
                obsolete = true;
              };
            };
          };
        }
      ];
    }).config.warnings;
  expected = [
    "Workaround `due` in modules/demo.nix: r (u) passed its review date 2026-12-05. Check upstream, then remove it or set a new reviewBy."
    "Workaround `gone` in modules/demo.nix: r (u) is obsolete. Remove it and its entry."
  ];
  value = workaround (
    entry
    // {
      name = "pin";
      reviewBy = "2027-01-01";
      today = "2026-12-05";
    }
  ) 42;
in
assert lib.assertMsg (
  warnings == expected
) "playbook.workarounds warned ${builtins.toJSON warnings}";
assert value == 42;
pkgs.runCommandLocal "playbook-workarounds" { } "touch $out"
