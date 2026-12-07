self:
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.programs.pulsar;
in
{
  options.programs.pulsar = {
    enable = lib.mkEnableOption "Pulsar, a desktop shell for the niri compositor";

    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.default;
      defaultText = lib.literalExpression "pulsar.packages.\${system}.default";
      description = "The Pulsar package to use.";
    };

    autostart = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Start Pulsar with the graphical session, as a systemd user service
        (`pulsar.service`, part of `graphical-session.target`, which niri's
        session starts). Turn it off to start it yourself, e.g. with niri's
        `spawn-at-startup "pulsar" "run"`.
      '';
    };

    fonts = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Install the fonts Pulsar is drawn with: Geist, Geist Mono and GeistMono Nerd Font.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    fonts.packages = lib.mkIf cfg.fonts [
      pkgs.geist-font
      pkgs.nerd-fonts.geist-mono
    ];

    # what the panels read (batteries), and the polkit agent
    # Pulsar provides needs polkit itself
    services.upower.enable = lib.mkDefault true;
    security.polkit.enable = lib.mkDefault true;

    systemd.user.services.pulsar = lib.mkIf cfg.autostart {
      description = "Pulsar desktop shell";
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      wantedBy = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${cfg.package}/bin/pulsar run";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };
  };
}
