{ pkgs, ... }:
let
  inherit (pkgs) lib;
  source = "/nix/store/00000000000000000000000000000000-source";
  host = import "${pkgs.path}/nixos/lib/eval-config.nix" {
    inherit (pkgs.stdenv.hostPlatform) system;
    modules = [
      ../needs.nix
      {
        _file = "/nix/store/11111111111111111111111111111111-source/modules/upstream.nix";
        services.timesyncd.enable = true;
        systemd.services.upstream-unit.script = "true";
      }
      {
        _file = "${source}/hosts/demo.nix";
        boot.loader.grub.enable = false;
        fileSystems."/" = {
          device = "/dev/null";
          fsType = "ext4";
        };
        system.stateVersion = "26.05";
        services.openssh.enable = true;
        services.timesyncd.enable = true;
        environment.systemPackages = [ pkgs.hello ];
        systemd.services.backup.script = "true";
        systemd.services.upstream-unit.serviceConfig.Nice = 5;
        playbook.needs.remote-shell = {
          experience = "An admin opens a shell on the host from a laptop.";
          servedBy = [
            "services.openssh"
            "services.gone"
          ];
        };
      }
      {
        _file = "nixos@backups";
        services.postgresql.enable = lib.mkIf true true;
      }
    ];
  };
  result = import ../roots.nix source host;
  rootNames = map (r: r.root) result.unserved;
  at = name: (lib.findFirst (r: r.root == name) { at = [ ]; } result.unserved).at;
in
assert lib.assertMsg (
  rootNames == [
    "environment.systemPackages.hello"
    "services.postgresql"
    "services.timesyncd"
    "systemd.services.backup"
  ]
) "roots no need explains: ${builtins.toJSON result.unserved}";
assert lib.assertMsg (result.roots == 5) "roots counted: ${toString result.roots}";
assert lib.assertMsg (
  at "services.postgresql" == [ "nixos@backups" ]
  && at "systemd.services.backup" == [ "hosts/demo.nix" ]
) "roots are named by where the project declares them: ${builtins.toJSON result.unserved}";
assert lib.assertMsg (
  result.lost == [
    {
      need = "remote-shell";
      missing = "services.gone";
    }
  ]
) "needs that lost a root: ${builtins.toJSON result.lost}";
pkgs.runCommandLocal "playbook-roots" { } ''
  touch $out
''
