{ pkgs, ... }:
let
  inherit (pkgs) lib;
  inherit (import ../workarounds.nix)
    module
    workaround
    workaroundProbe
    workaroundProbes
    ;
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
  probe =
    name: exit:
    workaroundProbe {
      inherit pkgs name;
      breaks = "the ${name} breakage";
      reproduce = pkgs.writeShellScript "reproduce-${name}" "exit ${toString exit}";
    };
  still = probe "still" 0;
  fixed = probe "fixed" 1;
  probes = workaroundProbes {
    host.config = {
      playbook.workarounds = {
        still = entry // {
          probe = still;
        };
        none = entry // {
          probe = null;
        };
      };
      home-manager.users.someone.playbook.workarounds.fixed = entry // {
        probe = fixed;
      };
    };
  };
in
assert lib.assertMsg (
  warnings == expected
) "playbook.workarounds warned ${builtins.toJSON warnings}";
assert value == 42;
assert lib.assertMsg (
  builtins.attrNames probes == [
    "workaround-fixed"
    "workaround-still"
  ]
) "workaroundProbes collected ${builtins.toJSON (builtins.attrNames probes)}";
pkgs.runCommandLocal "playbook-workarounds" { } ''
  test -e ${still}
  if bash ${../workaround-probe.sh} fixed "the fixed breakage" ${pkgs.writeShellScript "gone" "exit 1"} 2>err; then
    echo "a probe whose breakage no longer reproduces must fail" >&2
    exit 1
  fi
  grep -q "no longer reproduces" err
  if bash ${../workaround-probe.sh} broken "the broken breakage" ${pkgs.writeShellScript "crash" "exit 127"} 2>err; then
    echo "a probe that crashes must fail" >&2
    exit 1
  fi
  grep -q "before it could tell" err
  touch $out

''
