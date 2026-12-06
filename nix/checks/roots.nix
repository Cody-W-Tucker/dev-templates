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
      {
        _file = "nixos@web/server/{host=demo}";
        services.nginx.enable = true;
        playbook.needs.web.experience = "A browser reaches the site by name.";
      }
    ];
  };
  result = import ../roots.nix source host;
  servedOf = name: (lib.findFirst (n: n.name == name) { roots = null; } result.needs).roots;
  denNeeds = import ../den-needs.nix {
    aspects = [
      {
        identity = "media";
        isNamed = true;
        meta.need = "Everything I collect sits in one library.";
        includes = [
          { name = "jellyfin"; }
          (_: { })
        ];
      }
      {
        identity = "jellyfin";
        isNamed = true;
        meta.need = "I watch movies and TV.";
        includes = null;
      }
      {
        identity = "paperless/scanner";
        isNamed = true;
        meta.need.experience = "A document I scan lands in Paperless.";
      }
      {
        identity = "tika";
        isNamed = true;
        meta.need = {
          experience = "Paperless reads office files.";
          partOf = "paperless";
        };
      }
      {
        identity = "shell";
        isNamed = true;
        meta = { };
      }
      {
        identity = "anonymous";
        isNamed = false;
        meta.need = "Never a need.";
      }
    ];
  };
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
assert lib.assertMsg (result.roots == 6) "roots counted: ${toString result.roots}";
assert lib.assertMsg
  (servedOf "web" == [ "services.nginx" ] && servedOf "remote-shell" == [ "services.openssh" ])
  "a need named by a location serves the roots declared there and below: ${builtins.toJSON result.needs}";
assert lib.assertMsg (
  denNeeds == {
    media = {
      experience = "Everything I collect sits in one library.";
      partOf = null;
    };
    jellyfin = {
      experience = "I watch movies and TV.";
      partOf = "media";
    };
    "paperless/scanner" = {
      experience = "A document I scan lands in Paperless.";
      partOf = "paperless";
    };
    tika = {
      experience = "Paperless reads office files.";
      partOf = "paperless";
    };
  }
) "denNeeds read the aspect tree as ${builtins.toJSON denNeeds}";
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
pkgs.runCommandLocal "playbook-roots" { nativeBuildInputs = [ pkgs.jq ]; } ''
  jq -rs --arg top "" -f ${../needs-tree.jq} ${./needs-tree.json} >tree
  diff -u ${./needs-tree.txt} tree
  jq -rs --arg top media -f ${../needs-tree.jq} ${./needs-tree.json} >part
  head -n 4 ${./needs-tree.txt} | diff -u - part
  touch $out
''
