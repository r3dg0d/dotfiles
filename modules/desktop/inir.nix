{ options, pkgs, inputs, vars, ... }:

{
  services.displayManager.sddm = {
    theme = "ii-pixel";
    extraPackages = with pkgs.kdePackages; [ qt5compat qtsvg qtdeclarative ];
  };
  environment.systemPackages = [ (pkgs.callPackage (inputs.inir + "/nix/sddm-theme.nix") {
    inherit pkgs;
    background = ../../home/wallpapers/Basalt.png;
  }) ];
  programs.inir = {
    enable = true;
    users = [ vars.user ];
    # Carry the recorder toggle fix until it is upstream (see patches/README.md).
    package = options.programs.inir.package.default.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ [ ../../patches/inir-recorder-toggle.patch ];
    });
    niriConfig.seed = false;
  };
}
