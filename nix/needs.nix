{ kintsugi }:
{ lib, ... }:
{
  key = "github:Cody-W-Tucker/dev-templates#needs";
  imports = [
    kintsugi.nixosModules.needs
    (lib.mkAliasOptionModule [ "playbook" "needs" ] [ "kintsugi" "needs" ])
  ];
}
