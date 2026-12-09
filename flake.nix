{
  description = "r3dg0d's NixOS workstation: niri + iNiR shell + Home Manager";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/3fa8acbc070dd90e4fca0ddf94ed5d7a891c889b";
    # A few packages (claude-code, ChatGPT, WiVRn) track nixos-unstable.
    unstable.url = "github:NixOS/nixpkgs/b758f1622588b4d5ce019971748a68be80e5943c";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # iNiR: the Quickshell desktop shell for niri.
    inir = {
      url = "github:snowarch/inir/121f0c7ace98f5a757a25f4923d9b9d734a6a7bc";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # NiriCapture: screenshots and recording for niri (my port of HyprCapture).
    niricapture = {
      url = "github:r3dg0d/NiriCapture/v0.1.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # PrivSec toolkit: privacy CLI tools, the `privsec` command and their
    # iNiR widgets (Home Manager module, see hosts/workstation).
    privsec-tools = {
      url = "github:r3dg0d/privsec-tools/v0.3.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Helium browser (not in nixpkgs), used for web-app shortcuts.
    helium.url = "github:amaanq/helium-flake/ae0f6aa2386da60f48ab8c5e12cfbc85159d53f7";
  };

  outputs = { nixpkgs, home-manager, inir, niricapture, ... }@inputs:
    let
      # Machine-specific values live here, in one place.
      vars = {
        user = "r3dg0d";
        hostName = "nixos";
        # Where this repository is checked out on the machine (used by the
        # NixOS Updates widget to evaluate and rebuild the system).
        flakePath = "/etc/nixos/workstation-flake";
      };
    in
    {
      nixosConfigurations.${vars.hostName} = nixpkgs.lib.nixosSystem {
        specialArgs = { inherit inputs vars; };
        modules = [
          ./hosts/workstation/configuration.nix
          inir.nixosModules.default
          niricapture.nixosModules.default
          home-manager.nixosModules.home-manager
        ];
      };

      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixpkgs-fmt;
    };
}
