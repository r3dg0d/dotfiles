# WiVRn: OpenXR streaming server for standalone headsets (Quest etc.) over Wi-Fi.
# Headset: install WiVRn from the Meta Horizon store / Play store (or sideload the
# APK from the matching GitHub release); server and headset versions MUST match.
{ config, pkgs, inputs, ... }:
let
  # nixos-26.05 ships WiVRn 26.6.2; the headset store app is on 26.9, so take
  # only WiVRn from unstable to keep the versions matched.
  unstable = import inputs.unstable {
    localSystem = pkgs.stdenv.hostPlatform.system;
    config.allowUnfree = true;
  };
in
{
  services.wivrn = {
    enable = true;
    package = unstable.wivrn;     # bundles xrizer/OpenComposite for OpenVR games (VRChat)
    autoStart = true;             # user service starts with the graphical login
    highPriority = true;          # cap_sys_nice wrapper -> realtime compositor priority
    openFirewall = true;          # TCP+UDP 9757; module also enables avahi (mDNS 5353 opened by avahi)
    steam.importOXRRuntimes = true;
    # Use the final wrapped Steam (with proton-cachyos-rtsp) when launching games from the headset.
    steam.package = config.programs.steam.package;
    config = {
      enable = true;
      json.encoder = {
        # nixpkgs WiVRn is built without CUDA, so NVENC isn't available;
        # Vulkan video encode runs on the 4090's NVENC hardware anyway.
        encoder = "vulkan";
        codec = "h265";
      };
    };
  };

  # Bake the OpenXR import into Steam's own environment too, so it works for
  # Steam games immediately (no re-login needed for the session variable).
  # Steam's FHS env must come from the SAME nixpkgs as WiVRn: WiVRn (unstable) and its xrizer are linked against
  # glibc 2.43+, and Proton loads them into the game process inside Steam's container, which uses the FHS env's
  # glibc. A stable (2.42) Steam made every Proton game fail to load the OpenXR runtime / xrizer.
  programs.steam.package = unstable.steam.override {
    extraEnv.PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES = "1";
  };
}
