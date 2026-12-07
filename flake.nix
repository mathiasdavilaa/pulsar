{
  description = "Pulsar: a desktop shell for the niri Wayland compositor, built with Quickshell";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        pulsar = pkgs.callPackage ./nix/package.nix { };
        default = pulsar;
      });

      overlays.default = final: _prev: {
        pulsar = final.callPackage ./nix/package.nix { };
      };

      # programs.pulsar.enable = true;
      nixosModules.default = import ./nix/module.nix self;
      nixosModules.pulsar = self.nixosModules.default;

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
