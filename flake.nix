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
      # which commit a build comes from: Settings → About shows it
      build = {
        rev = self.shortRev or self.dirtyShortRev or "unknown";
        date =
          let
            d = self.lastModifiedDate or "";
          in
          if d == "" then "" else "${builtins.substring 0 4 d}-${builtins.substring 4 2 d}-${builtins.substring 6 2 d}";
      };
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        pulsar = pkgs.callPackage ./nix/package.nix build;
        default = pulsar;
      });

      overlays.default = final: _prev: {
        pulsar = final.callPackage ./nix/package.nix build;
      };

      # programs.pulsar.enable = true;
      nixosModules.default = import ./nix/module.nix self;
      nixosModules.pulsar = self.nixosModules.default;

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
