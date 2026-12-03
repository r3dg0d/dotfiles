{ pkgs, ... }:

let
  inherit (pkgs) lib;
  claudeDesktop = pkgs.stdenv.mkDerivation rec {
    pname = "claude-desktop";
    version = "6.28899.6";

    # This digest comes from Anthropic's signed amd64 APT index.
    src = pkgs.fetchurl {
      url = "https://downloads.claude.ai/claude-desktop/apt/stable/pool/main/c/claude-desktop/claude-desktop_${version}_amd64.deb";
      hash = "sha256-fjgWAdhlcBSWQ9Uum4nCZXWrEvp4iqQf/dTMpbBjjPg=";
    };

    nativeBuildInputs = with pkgs; [ autoPatchelfHook dpkg makeWrapper wrapGAppsHook3 ];
    buildInputs = with pkgs; [
      alsa-lib at-spi2-core cairo cups dbus expat gdk-pixbuf glib gtk3
      libdrm libgbm libnotify libsecret libx11 libxcb libxcomposite
      libxdamage libxext libxfixes libxkbcommon libxrandr libxtst
      libcap_ng libseccomp libpulseaudio nss nspr pango pipewire systemd util-linux vulkan-loader
      stdenv.cc.cc zlib
    ];
    runtimeDependencies = with pkgs; [ libGL libnotify libpulseaudio libsecret vulkan-loader ];
    dontWrapGApps = true;
    dontStrip = true;

    unpackPhase = ''
      runHook preUnpack
      mkdir payload
      dpkg-deb --fsys-tarfile "$src" | tar --no-same-permissions -xf - -C payload
      chmod u-s payload/usr/lib/claude-desktop/chrome-sandbox
      runHook postUnpack
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p "$out/libexec" "$out/bin"
      cp -r payload/usr/lib/claude-desktop "$out/libexec/"
      cp -r payload/usr/share "$out/"
      runHook postInstall
    '';

    preFixup = ''
      addAutoPatchelfSearchPath "$out/libexec/claude-desktop"
      makeWrapper "$out/libexec/claude-desktop/claude-desktop" "$out/bin/claude-desktop" \
        "''${gappsWrapperArgs[@]}" \
        --add-flags "--disable-setuid-sandbox" \
        --prefix PATH : "${lib.makeBinPath [ pkgs.xdg-utils ]}"
    '';

    meta = {
      description = "Official Anthropic Claude Desktop Linux beta";
      homepage = "https://claude.ai/download";
      license = lib.licenses.unfree;
      mainProgram = "claude-desktop";
      platforms = [ "x86_64-linux" ];
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    };
  };
in
{
  environment.systemPackages = [ claudeDesktop ];
}
