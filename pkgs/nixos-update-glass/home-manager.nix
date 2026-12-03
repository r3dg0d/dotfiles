{ config, lib, pkgs, ... }:
let
  cfg = config.programs.nixosUpdateGlass;
  askpass = pkgs.writeShellScript "nixos-update-glass-askpass" ''
    exec ${pkgs.kdePackages.kdialog}/bin/kdialog --title "NixOS Updates" \
      --password "Authorize the system updates you reviewed in NixOS Updates."
  '';
  privileged = pkgs.writeShellScript "nixos-update-glass-admin" ''
    exec ${pkgs.coreutils}/bin/env -i HOME=/root USER=root LANG=C.UTF-8 \
      PATH="/run/wrappers/bin:/run/current-system/sw/bin" \
      ${pkgs.python3}/bin/python3 -I ${./privileged.py} \
      ${lib.escapeShellArg cfg.flakePath} ${lib.escapeShellArg cfg.output} \
      ${pkgs.nix}/bin/nix ${pkgs.nix}/bin/nix-env ${pkgs.fwupd}/bin/fwupdmgr "$@"
  '';
  checker = pkgs.writeShellScript "nixos-update-glass-check" ''
    export PATH="${lib.makeBinPath [ pkgs.nix pkgs.flatpak pkgs.fwupd ]}:$PATH"
    export NIXOS_UPDATES_ADMIN="${privileged}"
    export SUDO_ASKPASS="${askpass}"
    export NIXOS_UPDATES_FLATPAK="${pkgs.flatpak}/bin/flatpak"
    exec ${pkgs.python3}/bin/python3 ${./check.py} ${lib.escapeShellArg cfg.flakePath} ${lib.escapeShellArg cfg.output} ${lib.escapeShellArg config.home.username} "$@"
  '';
  widget = pkgs.runCommand "nixos-update-glass-widget" {} ''
    mkdir "$out"
    cp -r ${./widget}/. "$out/"
    chmod u+w "$out/UpdateState.qml"
    substituteInPlace "$out/UpdateState.qml" --replace-fail @checker@ "${checker}"
  '';
  launcher = pkgs.writeShellScriptBin "nixos-update-glass" ''
    runtime="''${XDG_DATA_HOME:-$HOME/.local/share}/inir/runtime/current/bin/qs"
    if [ ! -x "$runtime" ]; then runtime=qs; fi
    exec "$runtime" ipc -c inir call nixosUpdateGlass open
  '';
in {
  options.programs.nixosUpdateGlass = {
    enable = lib.mkEnableOption "the NixOS Updates Quickshell widget";
    flakePath = lib.mkOption { type = lib.types.str; };
    output = lib.mkOption { type = lib.types.str; };
  };
  config = lib.mkIf cfg.enable {
    home.packages = [ launcher ];
    xdg.configFile."inir/widgets/nixos-update-glass".source = widget;
    xdg.desktopEntries.nixos-update-glass = {
      name = "NixOS Updates";
      exec = "nixos-update-glass";
      icon = "system-software-update";
      categories = [ "System" ];
    };
  };
}
