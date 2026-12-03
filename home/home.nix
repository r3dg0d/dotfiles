{ config, lib, pkgs, ... }:

let
  # First-run iNiR settings, with this user's home directory filled in.
  inirDefaults = pkgs.writeText "inir-defaults.json"
    (builtins.replaceStrings [ "@HOME@" ] [ config.home.homeDirectory ]
      (builtins.readFile ./inir-defaults.json));
in
{
  home.stateVersion = "26.05";

  xdg.configFile."niri" = {
    source = ./niri;
    recursive = true;
  };

  home.pointerCursor = {
    enable = true;
    package = pkgs.bibata-cursors;
    name = "Bibata-Modern-Ice";
    size = 24;
  };

  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    icon-theme = "Papirus-Dark";
    cursor-theme = "Bibata-Modern-Ice";
    cursor-size = 24;
  };

  xdg.dataFile = {
    "wallpapers/iNiR".source = ./wallpapers;
  } // lib.genAttrs (map (id: "applications/" + id + ".desktop") [
    "appimage-run" "blueman-adapters" "blueman-manager"
    "com.github.wwmm.easyeffects" "darklystyleconfig" "geoclue-demo-agent"
    "geoclue-where-am-i" "gvim" "kcm_darklydecoration" "kcm_filetypes"
    "kdesystemsettings" "kitty" "kitty-open" "ktelnetservice6" "kvantummanager"
    "lsp-plugins" "mpv" "nm-applet" "org.kde.kdialog" "org.kde.keditfiletype"
    "org.kde.kiod6" "org.kde.plasma.browser_integration.host"
    "org.kde.plasma.settings.open" "org.pulseaudio.pavucontrol" "org.quickshell"
    "qt6ct" "re.fossplant.songrec" "swappy" "systemsettings" "umpv" "vim"
  ]) (_: { text = "[Desktop Entry]\nType=Application\nName=Hidden\nHidden=true\n"; });

  # iNiR keeps these settings writable for in-shell customization.
  home.activation.seedInir = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [[ ! -e "$HOME/.config/inir/config.json" && ! -d "$HOME/.config/illogical-impulse" ]]; then
      run install -d -m 0700 "$HOME/.config/inir"
      run install -m 0600 ${inirDefaults} "$HOME/.config/inir/config.json"
    fi
  '';

  programs.ghostty = {
    enable = true;
    package = null;
    systemd.enable = false;
    settings = {
      font-family = "JetBrainsMono Nerd Font";
      font-size = 12;
      background = "151820";
      foreground = "dce2ef";
      cursor-color = "aabfe9";
      selection-background = "33405a";
      selection-foreground = "f0f3fa";
      background-opacity = 0.96;
      window-padding-x = 14;
      window-padding-y = 11;
    };
  };
}
