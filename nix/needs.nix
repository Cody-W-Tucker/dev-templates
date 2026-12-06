{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  key = "github:Cody-W-Tucker/dev-templates#needs";
  options.playbook.needs = mkOption {
    description = "Why a root is here: the experience someone outside the project relies on it for, which nothing in the code can show. Declare one only where the reason is not obvious; `playbook-roots` lists the roots no need explains. A need named by a module's location, such as a Den aspect path like \"paperless/scanner\", serves every root that location and the ones below it declare, with no `servedBy`.";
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
            description = "Roots that serve it from somewhere its name does not cover, as `playbook-roots` names them, such as \"services.immich\" or \"environment.systemPackages.ripgrep\"; in a Home Manager configuration, relative to the user.";
          };
          partOf = mkOption {
            type = types.nullOr types.str;
            default = null;
            description = "The need this one is a part of, so `playbook-roots needs` shows it under its whole.";
          };
        };
      }
    );
  };
}
