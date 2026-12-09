{ config, pkgs, inputs, vars, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../../modules/hardware/nvidia.nix
    ../../modules/hardware/kernel.nix
    ../../modules/services/mullvad.nix
    ../../modules/services/gvfs.nix
    ../../modules/desktop/niri.nix
    ../../modules/desktop/inir.nix
    ../../modules/desktop/niricapture.nix
    ../../modules/gaming/vrchat.nix
    ../../modules/gaming/steamvr.nix
    ../../modules/gaming/wivrn.nix
    ../../modules/applications/chatgpt.nix
    ../../modules/applications/claude-desktop.nix
    ../../modules/applications/webapps.nix
    ../../modules/applications/reclip.nix
    ../../modules/applications/qbittorrent.nix
  ];

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = vars.hostName;
  networking.networkmanager.enable = true;
  time.timeZone = "America/Los_Angeles";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";
  services.xserver.xkb.layout = "us";

  hardware.enableRedistributableFirmware = true;
  hardware.graphics = { enable = true; enable32Bit = true; };
  hardware.bluetooth.enable = true;
  services.fwupd.enable = true;
  services.flatpak.enable = true;

  security.rtkit.enable = true;
  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # JACK apps run through `pw-jack` (installed below) instead of the
    # deprecated global jack.enable, which sets LD_LIBRARY_PATH system-wide.
    wireplumber.enable = true;
  };

  users.users.${vars.user} = {
    isNormalUser = true;
    uid = 1000;
    description = vars.user;
    extraGroups = [ "wheel" "networkmanager" "video" "audio" "input" ];
    # The password hash lives outside the repository (root-only, not in git).
    hashedPasswordFile = "/etc/nixos/secrets/${vars.user}.passwd";
  };
  users.mutableUsers = true;

  environment.systemPackages = (with pkgs; [
    git gh curl wget vim jq openssl file unzip
    nodejs_24
    ghostty equibop nautilus ffmpegthumbnailer appimage-run
    desktop-file-utils papirus-icon-theme
    pipewire.jack # pw-jack
  ]) ++ [
    (import inputs.unstable {
      system = pkgs.stdenv.hostPlatform.system;
      config.allowUnfree = true;
    }).claude-code
  ];
  environment.pathsToLink = [ "/share/applications" "/share/icons" ];
  environment.sessionVariables.NIXOS_OZONE_WL = "1";
  fonts.packages = with pkgs; [ noto-fonts noto-fonts-color-emoji nerd-fonts.jetbrains-mono ];

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = [ "root" "@wheel" ];
  nixpkgs.config.allowUnfree = true;

  programs.nix-ld.enable = true;

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "pre-inir-20261124";
    users.${vars.user} = {
      imports = [
        ../../home/home.nix
        ../../pkgs/nixos-update-glass/home-manager.nix
        inputs.privsec-tools.homeManagerModules.default
      ];
      programs.nixosUpdateGlass = {
        enable = true;
        inherit (vars) flakePath;
        output = config.networking.hostName;
      };
      # PrivSec tools, `privsec`, their iNiR widgets and the Control Center.
      programs.privsec.enable = true;
    };
  };

  services.openssh.enable = false;
  system.stateVersion = "26.05";
}
