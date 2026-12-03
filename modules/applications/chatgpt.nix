{ pkgs, inputs, ... }:
let
  # Official ChatGPT desktop app (includes Codex) from unstable; Linux build is
  # a public preview and not in the stable channel.
  chatgpt = (import inputs.unstable { system = pkgs.stdenv.hostPlatform.system; config.allowUnfree = true; }).chatgpt;
in
{
  # Upstream .desktop registers for http/https, which can hijack the default
  # browser; keep only the codex:// handler and document types.
  environment.systemPackages = [
    (pkgs.symlinkJoin {
      name = "chatgpt-desktop";
      paths = [ chatgpt ];
      postBuild = ''
        rm $out/share/applications/chatgpt.desktop
        sed -e 's#x-scheme-handler/http;x-scheme-handler/https;##' \
          ${chatgpt}/share/applications/chatgpt.desktop > $out/share/applications/chatgpt.desktop
      '';
    })
  ];
}
