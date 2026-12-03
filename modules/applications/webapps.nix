# Browser-app-mode shortcut for X.com, plus Mission Center. Helium isn't in nixpkgs; pinned to a specific commit of
# a third-party flake (verified it builds: helium-0.19.3.1).
{ pkgs, inputs, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
  helium = inputs.helium.packages.${system}.default;

  mkWebapp = { id, name, url, icon }:
    pkgs.runCommand "r3dg0d-webapp-${id}" { } ''
      mkdir -p $out/share/applications $out/share/icons/r3dg0d-webapps
      cp ${icon} $out/share/icons/r3dg0d-webapps/${id}.png
      cat > $out/share/applications/r3dg0d-webapp-${id}.desktop <<DESKTOP
[Desktop Entry]
Type=Application
Version=1.0
Name=${name}
Comment=${name} web app
Exec=${helium}/bin/helium --app=${url} --class=webapp-${id}
Icon=$out/share/icons/r3dg0d-webapps/${id}.png
Terminal=false
Categories=Network;WebBrowser;
StartupWMClass=webapp-${id}
DESKTOP
    '';

  webapps = [
    { id = "x"; name = "X"; url = "https://x.com/"; icon = ./webapp-icons/x.png; }
  ];
in
{
  environment.systemPackages = [ helium pkgs.mission-center ] ++ (map mkWebapp webapps);
}
