# home-manager module for herdr, a terminal workspace manager for AI coding
# agents. Named `programs.herdr` by home-manager convention - if home-manager
# ever ships its own, delete this one rather than renaming it.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.herdr;
  tomlFormat = pkgs.formats.toml { };
in
{
  options.programs.herdr = {
    enable = lib.mkEnableOption "herdr, a terminal workspace manager for AI coding agents";

    package = lib.mkPackageOption pkgs "herdr" { };

    settings = lib.mkOption {
      type = tomlFormat.type;
      default = { };
      example = lib.literalExpression ''{ theme.name = "terminal"; }'';
      description = ''
        Seeded into {file}`$XDG_CONFIG_HOME/herdr/config.toml` only if that file
        does not exist yet. herdr rewrites the file itself (`config reset-keys`,
        `channel set`, the in-app settings), so it cannot be a managed store
        symlink and later changes here do not reach an existing config.
        `herdr --default-config` prints every key with its default.
      '';
    };

    claudeIntegration = {
      enable = lib.mkEnableOption ''
        herdr's Claude Code SessionStart hook, without which the sidebar shows no
        live per-pane agent state. `integration install` is idempotent and
        version-stamped, so it re-runs on every switch
      '';

      after = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ "writeBoundary" ];
        example = [ "claudeCodeSettings" ];
        description = ''
          Activation entries to order the hook install after. Set this to
          whichever entry rewrites {file}`~/.claude/settings.json` on this host,
          so the install finds a writable regular file rather than a store
          symlink.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];

    # A store binary cannot replace itself, so herdr's own updater only costs a
    # request and an update nag; the version is whatever nixpkgs pins.
    programs.herdr.settings.update = {
      version_check = lib.mkDefault false;
      manifest_check = lib.mkDefault false;
    };

    home.activation.herdrSeedConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      herdrConfig="${config.xdg.configHome}/herdr/config.toml"
      if [ ! -e "$herdrConfig" ]; then
        run mkdir -p "$(dirname "$herdrConfig")"
        run install -m644 ${tomlFormat.generate "herdr-config.toml" cfg.settings} "$herdrConfig"
      fi
    '';

    home.activation.herdrClaudeIntegration = lib.mkIf cfg.claudeIntegration.enable (
      lib.hm.dag.entryAfter cfg.claudeIntegration.after ''
        run ${cfg.package}/bin/herdr integration install claude
      ''
    );
  };
}
