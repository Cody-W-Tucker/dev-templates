{ lib, call }:
dir:
let
  entries = lib.filterAttrs (
    name: type:
    (type == "regular" && lib.hasSuffix ".nix" name)
    || (type == "directory" && builtins.pathExists (dir + "/${name}/default.nix"))
  ) (builtins.readDir dir);
in
lib.mapAttrs' (
  name: type:
  lib.nameValuePair (lib.removeSuffix ".nix" name) (
    call (if type == "directory" then dir + "/${name}/default.nix" else dir + "/${name}") { }
  )
) entries
