{
  packages,
  llmAgents,
  playbook,
}:
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  cfg = config.programs.playbook;
  inherit (pkgs.stdenv.hostPlatform) system;
  agents = llmAgents.${system};
  harness = packages.${system}.playbook-harness;
  bin = lib.getExe harness;
  agentShell = lib.getExe packages.${system}.playbook-agent-shell;
  ratchet = packages.${system}.ratchet;
  ratchetBin = lib.getExe ratchet;
  noMistakesRoot = "${config.home.homeDirectory}/.no-mistakes";
  languages = {
    nix = "nix";
    sh = "shellscript";
    bash = "shellscript";
    ts = "typescript";
    mts = "typescript";
    cts = "typescript";
    tsx = "typescriptreact";
    js = "javascript";
    mjs = "javascript";
    cjs = "javascript";
    jsx = "javascriptreact";
    py = "python";
    go = "go";
    rs = "rust";
    ex = "elixir";
    exs = "elixir";
    rb = "ruby";
    java = "java";
    kt = "kotlin";
    c = "c";
    h = "c";
    cc = "cpp";
    cpp = "cpp";
    hpp = "cpp";
    lua = "lua";
  };
  extensionToLanguage = lib.mapAttrs' (ext: lib.nameValuePair ".${ext}") languages;
  server = {
    command = bin;
    args = [ "lsp" ];
  };
  hooksFor = stopFormat: ratchetHarness: {
    PreToolUse = [
      {
        hooks = [
          {
            type = "command";
            command = "${ratchetBin} hook PreToolUse --harness ${ratchetHarness}";
            timeout = 5;
          }
        ];
      }
    ];
    Stop = [
      {
        hooks = [
          {
            type = "command";
            command = "${bin} turn --hook=${stopFormat}";
            timeout = 300;
          }
        ];
      }
    ];
  };
  has = name: options.programs ? ${name};
  enabled = name: has name && config.programs.${name}.enable;
  claudePlugin = pkgs.linkFarm "playbook-claude-plugin" {
    ".claude-plugin/plugin.json" = pkgs.writers.writeJSON "plugin.json" {
      name = "playbook";
      version = "1.0.0";
      description = "Reports the project's ast-grep rules as diagnostics while the agent edits.";
      author.name = "playbook";
    };
    ".lsp.json" = pkgs.writers.writeJSON "lsp.json" {
      playbook = server // {
        inherit extensionToLanguage;
      };
    };
  };
in
{
  options.programs.playbook = {
    enable = lib.mkEnableOption "the playbook in every coding agent harness: the project's end-of-turn check and its ast-grep rules as language server diagnostics";
    grok = lib.mkEnableOption "the language server in Grok, which Home Manager has no module to detect";
    skills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      readOnly = true;
      description = "Every skill the playbook loop runs on, by skill directory name: the playbook's own and `no-mistakes` for the pipeline `project ship` submits to. The harness configuration installs them.";
      default = playbook.skills // {
        no-mistakes = "${agents.no-mistakes.src}/skills/no-mistakes";
      };
    };
    interactiveContext = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "Instructions Pi receives only when No Mistakes did not start it, such as a standing permission to merge. Other harnesses take such text in their own context, because No Mistakes runs its steps with Pi.";
    };
    shell = lib.mkEnableOption "the agent shell in Claude Code, OpenCode and Pi: each command runs in the playbook's baseline runtime with the project flake's default dev shell, never its .envrc, loaded on top, so the dev shell carries only what the project adds";
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        home.packages = [
          harness
          agents.no-mistakes
          ratchet
        ];
      }
      (lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
        systemd.user.services.no-mistakes-daemon = {
          Unit.Description = "no-mistakes background daemon";
          Service = {
            Type = "simple";
            OOMPolicy = "continue";
            ExecStart = "${lib.getExe agents.no-mistakes} daemon run --root \"${noMistakesRoot}\"";
            Environment = [
              "PATH=\"${
                lib.concatStringsSep ":" (
                  lib.unique [
                    "${config.home.homeDirectory}/.local/bin"
                    "${config.home.homeDirectory}/bin"
                    "${config.home.profileDirectory}/bin"
                    "/etc/profiles/per-user/${config.home.username}/bin"
                    "/run/wrappers/bin"
                    "/run/current-system/sw/bin"
                    "/nix/var/nix/profiles/default/bin"
                  ]
                )
              }\""
              "NO_PROXY=127.0.0.1,localhost,::1"
              "no_proxy=127.0.0.1,localhost,::1"
            ];
            Restart = "always";
            RestartSec = 2;
          };
          Install.WantedBy = [ "default.target" ];
        };
        home.activation.noMistakesSelfManagedDaemon =
          lib.hm.dag.entryBefore [ "checkFilesChanged" "linkGeneration" "reloadSystemd" ]
            ''
              for unit in "${config.xdg.configHome}"/systemd/user/no-mistakes-daemon*.service; do
                if [ -f "$unit" ] && [ ! -L "$unit" ] && grep -q ' daemon run ' "$unit" && grep -Eq -- "--root [\"']?${lib.escapeRegex noMistakesRoot}[\"']?([[:space:]]|$)" "$unit"; then
                  run ${pkgs.systemd}/bin/systemctl --user disable --now "$(basename "$unit")" || true
                  run rm -f "$unit"
                fi
              done
            '';
      })
      (lib.optionalAttrs (has "claude-code") {
        programs.claude-code = lib.mkIf (enabled "claude-code") {
          settings = {
            hooks = hooksFor "claude" "claude" // {
              PostToolUse = [
                {
                  matcher = "Edit|Write";
                  hooks = [
                    {
                      type = "command";
                      command = "${bin} edit --nib --hook=claude";
                      timeout = 30;
                    }
                  ];
                }
              ];
            };
            env = lib.mkIf cfg.shell { CLAUDE_CODE_SHELL = agentShell; };
          };
          plugins.playbook = claudePlugin;
        };
      })
      (lib.optionalAttrs (has "codex") {
        programs.codex = lib.mkIf (enabled "codex") {
          hooks = hooksFor "claude" "codex";
        };
      })
      (lib.optionalAttrs (has "opencode") (
        lib.mkIf (enabled "opencode") {
          programs.opencode.settings.shell = lib.mkIf cfg.shell agentShell;
          xdg.configFile."opencode/plugins/playbook.js".source = pkgs.replaceVars ./opencode.js {
            harness = bin;
            ratchet = ratchetBin;
          };
        }
      ))
      (lib.optionalAttrs (has "pi-coding-agent") (
        lib.mkIf (enabled "pi-coding-agent") {
          programs.pi-coding-agent.settings = {
            packages = [ "npm:pi-lsp@0.1.8" ];
            shellPath = lib.mkIf cfg.shell agentShell;
          };
          home.file = {
            "${config.programs.pi-coding-agent.configDir}/extensions/playbook.js".source =
              pkgs.replaceVars ./pi.js
                {
                  harness = bin;
                  interactiveContext = pkgs.writeText "playbook-interactive-context.md" cfg.interactiveContext;
                };
            "${config.programs.pi-coding-agent.configDir}/lsp.json".text = builtins.toJSON {
              version = 1;
              servers = [
                {
                  id = "playbook";
                  enabled = true;
                  include = map (ext: "**/*.${ext}") (lib.attrNames languages);
                  rootMarkers = [ ".git" ];
                  bin = server.command;
                  inherit (server) args;
                  cwd = "{root}";
                  languageIdByExtension = extensionToLanguage;
                }
              ];
            };
          };
        }
      ))
      (lib.optionalAttrs (has "antigravity-cli") (
        lib.mkIf (enabled "antigravity-cli") {
          home.file.".gemini/config/hooks.json".text = builtins.toJSON {
            playbook = hooksFor "antigravity" "antigravity" // {
              PostToolUse = [
                {
                  matcher = "edit_file|write_file";
                  hooks = [
                    {
                      type = "command";
                      command = "${bin} edit --hook=antigravity";
                      timeout = 30;
                    }
                  ];
                }
              ];
            };
          };
        }
      ))
      (lib.mkIf cfg.grok {
        home.file.".grok/lsp.json".text = builtins.toJSON {
          playbook = server // {
            inherit extensionToLanguage;
          };
        };
      })
    ]
  );
}
