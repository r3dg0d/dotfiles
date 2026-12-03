# Steam + VRChat creator tooling.
#  - Steam with proton-cachyos-rtsp (CachyOS Proton + Proton-RTSP media patches,
#    https://github.com/wundervrc/proton-cachyos-rtsp) as a declarative compat tool.
#    In Steam: VRChat -> Properties -> Compatibility -> proton-cachyos-rtsp-...
#    One-time for YouTube/Twitch video players: `steam steam://unlockh264/`
#  - Blender, Unity Hub
{ config, lib, pkgs, ... }:
let
  proton-cachyos-rtsp = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "proton-cachyos-rtsp";
    version = "11.0-20260703-3";
    src = pkgs.fetchurl {
      url = "https://github.com/wundervrc/proton-cachyos-rtsp/releases/download/${pname}-${version}/${pname}-${version}.tar.xz";
      # from the release's .sha512sum
      sha512 = "7a36389fcf964f6e617f42c151b23cb12e38e690ba08b82b56786e7ea082af8286d60cbb5b0acbb8e4d6082df1d8929a900f13015a7e32ea31b0304e64047370";
    };
    # Steam's compat-tool layout: programs.steam.extraCompatPackages links the
    # `steamcompattool` output into STEAM_EXTRA_COMPAT_TOOLS_PATHS.
    outputs = [ "out" "steamcompattool" ];
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;   # prebuilt Steam Runtime binaries; leave untouched
    installPhase = ''
      runHook preInstall
      echo "${pname} ${version}: use the steamcompattool output" > $out
      mkdir -p $steamcompattool
      cp -a ${pname}-${version}/. $steamcompattool/
      runHook postInstall
    '';
  };

  # Proton-CachyOS 10 (final "sunset" release of the 10.0 series), from CachyOS upstream.
  proton-cachyos10 = pkgs.stdenvNoCC.mkDerivation rec {
    pname = "proton-cachyos";
    version = "10.0-sunset-slr";
    dirName = "${pname}-${version}-x86_64";
    src = pkgs.fetchurl {
      url = "https://github.com/CachyOS/proton-cachyos/releases/download/cachyos-${version}/${dirName}.tar.xz";
      # from the release's .sha512sum
      sha512 = "1fcb482c7bc0194108c26e99543e9920ead8b460f839444e49ce01a31e06e101bfe2f4e7e2f49046432e7c1db121fc3e5ca50618007ad10d6c9728516dc80269";
    };
    outputs = [ "out" "steamcompattool" ];
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    dontFixup = true;
    installPhase = ''
      runHook preInstall
      echo "${dirName}: use the steamcompattool output" > $out
      mkdir -p $steamcompattool
      cp -a ${dirName}/. $steamcompattool/
      runHook postInstall
    '';
  };

  # GE-Proton 10 (final release of the 10 series), pinned over nixpkgs' proton-ge-bin (11.x).
  ge-version = "GE-Proton10-34";
  ge-source = pkgs.fetchzip {
    url = "https://github.com/GloriousEggroll/proton-ge-custom/releases/download/${ge-version}/${ge-version}.tar.gz";
    hash = "sha256-lzPsYYcrp5NoT3B0WFj3o10Z7tXx7xva1wEP3edeuqM=";
  };
  ge-proton10 =
    if lib.versionAtLeast lib.trivial.release "26.11" then
      pkgs.proton-ge-bin.overrideAttrs (_: {
        version = ge-version;
        steamDisplayName = ge-version;
        src = ge-source;
        toolName = ge-version;
      })
    else
      (pkgs.proton-ge-bin.override { steamDisplayName = ge-version; }).overrideAttrs (_: {
        version = ge-version;
        steamDisplayName = ge-version;
        src = ge-source;
      });
in
{
  programs.steam = {
    enable = true;
    extraCompatPackages = [ proton-cachyos-rtsp proton-cachyos10 ge-proton10 ];
  };

}
