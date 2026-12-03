{ options, pkgs, ... }:

{
  services.mullvad-vpn = {
    enable = true;
  } // (if options.services.mullvad-vpn ? gui then {
    gui.enable = true;
  } else {
    package = pkgs.mullvad-vpn;
  });
}
