# ReClip (github:averygan/reclip): self-hosted yt-dlp web UI. Not in nixpkgs,
# so it's packaged by hand below. It's a real server (Flask on 127.0.0.1:8899),
# not just a URL, so unlike r3dg0d-webapps.nix the launcher has to start it
# on demand: check if it's already up, launch it in the background if not,
# then open it in Helium. Depends on yt-dlp/ffmpeg from r3dg0d-ytdlp.nix.
{ pkgs, inputs, ... }:
let
  system = pkgs.stdenv.hostPlatform.system;
  helium = inputs.helium.packages.${system}.default;

  reclipSrc = pkgs.fetchFromGitHub {
    owner = "averygan";
    repo = "reclip";
    rev = "1d161d15a4fe93d9b3371377f0a421dc3e965b10";
    sha256 = "sha256-ffSd3Ao3jR0R2LR49gSgDix31rTgvTW8Qwcd2xMT1S4=";
  };

  pythonEnv = pkgs.python3.withPackages (ps: [ ps.flask ]);

  # app.py hardcodes its downloads dir next to itself; that's the (read-only)
  # Nix store here, so redirect it to $RECLIP_DOWNLOAD_DIR, set below.
  reclipApp = pkgs.stdenv.mkDerivation {
    pname = "reclip-app";
    version = "unstable-2026-10-15";
    src = reclipSrc;
    dontBuild = true;
    installPhase = ''
      mkdir -p $out/share/reclip
      cp -r . $out/share/reclip
      substituteInPlace $out/share/reclip/app.py \
        --replace-fail \
          'DOWNLOAD_DIR = os.path.join(os.path.dirname(__file__), "downloads")' \
          'DOWNLOAD_DIR = os.environ.get("RECLIP_DOWNLOAD_DIR", os.path.join(os.path.dirname(__file__), "downloads"))'
    '';
  };

  reclipServer = pkgs.writeShellApplication {
    name = "reclip-server";
    runtimeInputs = [ pythonEnv pkgs.yt-dlp pkgs.ffmpeg ];
    text = ''
      export RECLIP_DOWNLOAD_DIR="$HOME/.local/share/reclip/downloads"
      mkdir -p "$RECLIP_DOWNLOAD_DIR"
      cd ${reclipApp}/share/reclip
      exec python3 app.py
    '';
  };

  reclipLaunch = pkgs.writeShellApplication {
    name = "reclip-launch";
    runtimeInputs = [ pkgs.curl pkgs.util-linux helium reclipServer ];
    text = ''
      url="http://127.0.0.1:8899/"
      if ! curl -s -o /dev/null --max-time 1 "$url"; then
        mkdir -p "$HOME/.local/state/reclip"
        setsid -f reclip-server >> "$HOME/.local/state/reclip/server.log" 2>&1 < /dev/null
        for _ in $(seq 1 50); do
          curl -s -o /dev/null --max-time 1 "$url" && break
          sleep 0.2
        done
      fi
      exec helium --app="$url" --class=webapp-reclip
    '';
  };

  reclipDesktop = pkgs.runCommand "r3dg0d-webapp-reclip" { } ''
    mkdir -p $out/share/applications $out/share/icons/r3dg0d-webapps
    cp ${./webapp-icons/reclip.svg} $out/share/icons/r3dg0d-webapps/reclip.svg
    cat > $out/share/applications/r3dg0d-webapp-reclip.desktop <<DESKTOP
[Desktop Entry]
Type=Application
Version=1.0
Name=ReClip
Comment=Self-hosted media downloader (yt-dlp web UI)
Exec=${reclipLaunch}/bin/reclip-launch
Icon=$out/share/icons/r3dg0d-webapps/reclip.svg
Terminal=false
Categories=Network;
StartupWMClass=webapp-reclip
DESKTOP
  '';
in
{
  environment.systemPackages = [ reclipDesktop reclipServer ];
}
