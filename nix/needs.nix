{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  key = "github:Cody-W-Tucker/dev-templates#needs";
  options.playbook.needs = mkOption {
    description = "Why a root is here: the experience someone outside the project relies on it for, which nothing in the code can show. Declare one only where the reason is not obvious; `playbook-roots` lists the roots no need explains.";
    default = { };
    type = types.attrsOf (
      types.submodule {
        options = {
          experience = mkOption {
            type = types.str;
            description = "What its user sees, hears or does, in their terms, such as \"Photos taken on a phone appear in the library within a minute.\" Verify drives this when the need changes.";
          };
          servedBy = mkOption {
            type = types.listOf types.str;
            default = [ ];
            description = "The roots that serve it, as `playbook-roots` names them, such as \"services.immich\" or \"environment.systemPackages.ripgrep\"; in a Home Manager configuration, relative to the user.";
          };
        };
      }
    );
  };
}
