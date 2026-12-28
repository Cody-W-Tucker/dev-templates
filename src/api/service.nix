{
  name,
  packages,
  systemd-nix,
}:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.${name};
in
{
  imports = [
    {
      key = "systemd-nix";
      imports = [ systemd-nix.nixosModules.default ];
    }
  ];

  options.services.${name} = {
    enable = lib.mkEnableOption "the ${name} API";

    package = lib.mkOption {
      type = lib.types.package;
      default = packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalMD "the package this flake builds";
      description = "The server to run.";
    };

    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "The address to listen on. Keep the default behind a reverse proxy or tunnel.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8080;
      description = "The port to listen on. Each API on a host needs its own.";
    };

    environmentFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/secrets/${name}";
      description = "A file on the server with secret environment variables, one NAME=value per line.";
    };
  };

  config = lib.mkIf cfg.enable {
    systemd-nix =
      { systemd, ... }:
      {
        units."${name}.service" = {
          Unit = {
            Description = "${name} API";
            Wants = "network-online.target";
            After = "network-online.target";
          };
          Service = {
            ExecStart = systemd.exec [ (lib.getExe cfg.package) ];
            Environment = {
              HOST = cfg.host;
              PORT = toString cfg.port;
            };
            EnvironmentFile = cfg.environmentFile;
            Restart = "on-failure";
            RestartSec = "2s";
            DynamicUser = true;
            StateDirectory = name;
            MemoryMax = "512M";
            TasksMax = 256;
            CapabilityBoundingSet = [ ];
            LockPersonality = true;
            MemoryDenyWriteExecute = true;
            NoNewPrivileges = true;
            PrivateDevices = true;
            PrivateTmp = true;
            ProtectClock = true;
            ProtectControlGroups = true;
            ProtectHome = true;
            ProtectHostname = true;
            ProtectKernelLogs = true;
            ProtectKernelModules = true;
            ProtectKernelTunables = true;
            ProtectSystem = "strict";
            RestrictAddressFamilies = [
              "AF_INET"
              "AF_INET6"
              "AF_UNIX"
            ];
            RestrictNamespaces = true;
            RestrictRealtime = true;
            SystemCallArchitectures = "native";
            SystemCallFilter = [
              "@system-service"
              "~@privileged"
            ];
          };
          Install.WantedBy = "multi-user.target";
        };
      };
  };
}
