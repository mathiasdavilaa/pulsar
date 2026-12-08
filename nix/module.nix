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

    ddc = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Let Pulsar change external monitors' brightness over DDC/CI
        (`pulsar call brightness`): loads the i2c-dev kernel module and installs
        ddcutil's udev rules, which give the logged-in user access to the
        monitors' I2C buses (no group needed). The monitor needs DDC/CI turned on
        in its own menu.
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

    # brightness over DDC/CI: the I2C devices, and the user's access to them
    boot.kernelModules = lib.mkIf cfg.ddc [ "i2c-dev" ];
    services.udev.packages = lib.mkIf cfg.ddc [ pkgs.ddcutil ];

    systemd.user.services.pulsar = lib.mkIf cfg.autostart {
      description = "Pulsar desktop shell";
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      wantedBy = [ "graphical-session.target" ];
      # the user's own programs too, not only the unit's default PATH: links the shell
      # opens (xdg-open → the browser, the Spotify sign-in), apps it starts by name
      # (systemd expands %u and %h in the unit's PATH)
      path = [
        "/run/wrappers"
        "%h/.nix-profile"
        "/etc/profiles/per-user/%u"
        "/run/current-system/sw"
      ];
      serviceConfig = {
        ExecStart = "${cfg.package}/bin/pulsar run";
        Restart = "on-failure";
        RestartSec = 2;
      };
    };
  };
}
