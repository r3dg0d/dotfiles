<div align="center">

# dotfiles

**NixOS · niri · iNiR shell**

My workstation, fully declarative: a NixOS flake with Home Manager, the
[niri](https://github.com/niri-wm/niri) scrollable-tiling compositor and the
[iNiR](https://github.com/snowarch/inir) Quickshell desktop shell.

![NixOS 26.11](https://img.shields.io/badge/NixOS-26.11-5277c3?logo=nixos&logoColor=white)
![niri 26.04](https://img.shields.io/badge/niri-26.04-8a7cff)
![iNiR](https://img.shields.io/badge/shell-iNiR-1f2430)
![Home Manager](https://img.shields.io/badge/Home%20Manager-26.11-41439a)
![flakes](https://img.shields.io/badge/nix-flakes-7ebae4)

</div>

---

## Stack

| | |
| --- | --- |
| **OS** | NixOS 26.11 (flake, nixpkgs pinned), kernel 7.3 |
| **Compositor** | niri 26.04, modular config in `home/niri/config.d/` |
| **Shell** | iNiR (Quickshell): bar, overview, launcher, notifications, lock screen, OSDs, clipboard, region tools |
| **Login** | SDDM, iNiR's `ii-pixel` theme with the Basalt wallpaper |
| **Screenshots / recording** | [NiriCapture](https://github.com/r3dg0d/NiriCapture) + iNiR's recorder (kept in sync) |
| **Terminal** | Ghostty, JetBrainsMono Nerd Font 12 |
| **Theme** | dark (`prefer-dark`), WhiteSur-dark icons and Google Sans Flex (set in iNiR; Papirus-Dark is the declarative default), Bibata-Modern-Ice cursor (24), Darkly Qt style via the KDE platform theme |
| **Apps** | Nautilus, Helium (web apps), Equibop, Mission Center, qBittorrent, ChatGPT, Claude Desktop, Claude Code |
| **Audio** | PipeWire (Pulse, ALSA; JACK apps via `pw-jack`) + WirePlumber |
| **GPU** | NVIDIA open kernel module 595.104.02 (RTX 4090) |
| **VR** | WiVRn, SteamVR capability fix, VRChat with Proton-CachyOS / Proton-GE |
| **Other** | Mullvad VPN, Flatpak, fwupd, GVFS/udisks2, nix-ld |

![niri + iNiR desktop](docs/screenshots/desktop.jpg)

<sub>iNiR's Material (`ii`) panel family on niri, 3440×1440 scaled down. The
now-playing title in the bar is blurred. Wallpaper from Wallhaven (not
included); the declarative defaults are in [`home/wallpapers/`](home/wallpapers).</sub>

## My projects used here

- **[NiriCapture](https://github.com/r3dg0d/NiriCapture)**, my niri port of
  [HyprCapture](https://github.com/gfhdhytghd/HyprCapture): frozen-desktop
  region/screen/window screenshots with an annotation editor, and
  single-instance `wf-recorder` recording that iNiR's recorder widget sees and
  can stop. Pulled in as a flake input pinned to a release.
- **NixOS Updates widget** (`pkgs/nixos-update-glass/`): an iNiR widget that
  checks the flake, Flatpak and firmware for updates and applies the ones you
  review, authorising with `sudo` and a kdialog prompt.

## Layout

```text
.
├── flake.nix / flake.lock      inputs pinned to exact revisions
├── hosts/workstation/          host config + (sanitised) hardware-configuration.nix
├── modules/
│   ├── desktop/                niri, iNiR (+ SDDM theme, recorder patch), NiriCapture
│   ├── hardware/               NVIDIA driver, kernel
│   ├── services/               Mullvad, GVFS
│   ├── gaming/                 VRChat, SteamVR, WiVRn
│   └── applications/           ChatGPT, Claude Desktop, web apps, ReClip, qBittorrent
├── home/
│   ├── home.nix                Home Manager: niri config, cursor, GTK, Ghostty, iNiR first-run settings
│   ├── inir-defaults.json      seeded once; iNiR keeps its config writable after that
│   ├── niri/                   config.kdl + config.d/10…90 *.kdl
│   └── wallpapers/             Basalt, Tidal (3440×1440)
├── pkgs/nixos-update-glass/    iNiR update widget (Home Manager module)
├── patches/                    iNiR recorder toggle fix
└── docs/screenshots/           README screenshots
```

Machine-specific values (user name, host name, where the flake lives) are in
one `vars` block in [`flake.nix`](flake.nix). Only the host module imports
hardware-specific modules.

## Install

> [!WARNING]
> This is a personal configuration for one machine (Intel CPU, NVIDIA RTX
> 4090, 3440×1440 monitor). Read it before you build it, and never switch to
> it without replacing the hardware configuration.

Prerequisites: an installed NixOS system with flakes enabled
(`nix.settings.experimental-features = [ "nix-command" "flakes" ];`).

```sh
git clone https://github.com/r3dg0d/dotfiles.git
cd dotfiles

# 1. Your hardware: replace the sanitised file with your own.
nixos-generate-config --show-hardware-config > hosts/workstation/hardware-configuration.nix

# 2. Your values: edit the `vars` block in flake.nix (user, hostName, flakePath).

# 3. Your password: the user's hash is read from a root-only file outside git.
sudo install -d -m 700 /etc/nixos/secrets
mkpasswd -m yescrypt | sudo tee /etc/nixos/secrets/<user>.passwd >/dev/null
sudo chmod 600 /etc/nixos/secrets/<user>.passwd

# 4. Build first, then switch.
nixos-rebuild build --flake .#nixos
sudo nixos-rebuild switch --flake .#nixos
```

The flake output is named after `vars.hostName` (`nixos` here). Drop the
modules you do not want from `hosts/workstation/configuration.nix`; without
an NVIDIA GPU remove `modules/hardware/nvidia.nix` and
`modules/hardware/kernel.nix`. The output block in
`home/niri/config.d/90-user-extra.kdl` is for a 3440×1440 180 Hz monitor.

## Configuration notes

- **niri** is managed by Home Manager (`xdg.configFile."niri"`): edit
  `home/niri/config.d/*.kdl` here and rebuild. Check with
  `niri validate -c home/niri/config.kdl`.
- **iNiR** keeps `~/.config/inir/config.json` writable for its settings UI.
  `home/inir-defaults.json` is only copied on first run (panel family,
  default apps, icon theme, wallpaper).
- **iNiR recorder patch:** `patches/inir-recorder-toggle.patch` makes a second
  press of the record button stop the recording instead of starting another
  one, and finalises the file. See [`patches/README.md`](patches/README.md).
- **Environment** (set by niri for every app, `config.d/40-environment.kdl`):
  `XDG_CURRENT_DESKTOP=niri`, `QT_QPA_PLATFORM=wayland`,
  `QT_QPA_PLATFORMTHEME=kde`, `QT_STYLE_OVERRIDE=Darkly`,
  `ELECTRON_OZONE_PLATFORM_HINT=auto`; system-wide `NIXOS_OZONE_WL=1`.
- **Portals:** xdg-desktop-portal-wlr handles screencast and screenshot
  requests (outputs are picked with `slurp`).

## Keybindings

`Mod` is Super. The full list is in
[`home/niri/config.d/70-binds.kdl`](home/niri/config.d/70-binds.kdl);
iNiR shows a cheatsheet with `Mod+/`.

| Keys | Action |
| --- | --- |
| `Mod+T`, `Mod+Return` | Ghostty |
| `Mod+F` | Nautilus |
| `Super+W` | Browser (iNiR) |
| `Mod+Space` | iNiR overview / app search |
| `Mod+Tab` | niri overview |
| `Mod+V` | Clipboard history |
| `Mod+N` / `Mod+Ctrl+N` | Right sidebar / control panel |
| `Super+G` | iNiR overlay tools |
| `Mod+Comma` | iNiR settings |
| `Mod+Shift+Q` | Session menu |
| `Mod+Alt+L` | Lock |
| `Mod+Q` | Close window (asks if there is unsaved work) |
| `Mod+D` / `Mod+Shift+F` | Maximise column / fullscreen |
| `Mod+A` | Float / tile window |
| `Mod+R` | Cycle column width |
| `Mod+H/J/K/L`, arrows | Focus; with `Shift`, move |
| `Mod+1…9` / `Mod+Ctrl+1…9` | Go to / move column to workspace |
| `Print` | **NiriCapture** region screenshot with annotation |
| `Ctrl+Print` or `Mod+Print` / `Alt+Print` | niri screen / window screenshot |
| `Mod+Alt+R` | **NiriCapture** start/stop recording the focused screen |
| `Mod+Alt+Shift+R` | **NiriCapture** start/stop recording a region |
| `Mod+Shift+S` | iNiR region tools (screenshot, OCR, search, record) |
| `Mod+Shift+X` / `Mod+Shift+A` | iNiR OCR / Google Lens on a region |
| `Mod+Shift+R` | iNiR record a region with sound |
| `Ctrl+Alt+T` | Wallpaper selector |
| `Mod+Shift+W` | Cycle iNiR panel family |

## Screenshots and recording

[NiriCapture](https://github.com/r3dg0d/NiriCapture) is enabled in
`modules/desktop/niricapture.nix` from its flake input.

- `Print` runs `niricapture region`: the desktop freezes, you select and
  annotate, then save to `~/Pictures/Screenshots` and/or copy.
- `Mod+Alt+R` runs `niricapture-record toggle`: one recording per session in
  the `niricapture-recording.service` user unit, saved to
  `~/Videos/Recordings`.
- iNiR's bar indicator, recording OSD and stop button follow NiriCapture
  recordings, and `niricapture-record toggle` stops a recording that iNiR
  started, because both use `wf-recorder` on the same display.

## Security and privacy

The repository is public and holds no secrets:

- The user's password hash is read from `/etc/nixos/secrets/` at activation
  and is not in git. `.gitignore` blocks secrets, keys, env files, shell
  histories, logs, recordings and backups.
- Disk UUIDs are replaced with labels in the published hardware config.
- Private services that run on this machine are kept out of this repository.
- Changes are scanned with Gitleaks and TruffleHog before they are pushed.

## Previous setups

- The deep-space niri rice (Waybar, Fuzzel, Mako, Galaxy Quickshell widgets,
  deep-space SDDM theme) is on the
  [`archive/deep-space`](https://github.com/r3dg0d/dotfiles/tree/archive/deep-space) branch.
- The older Hyprland/Ambxst workstation config is on
  [`nixos-workstation-archive`](https://github.com/r3dg0d/dotfiles/tree/nixos-workstation-archive).

## Credits

- [niri](https://github.com/niri-wm/niri) and its contributors
- [iNiR](https://github.com/snowarch/inir) by snowarch, including the SDDM theme
- [HyprCapture](https://github.com/gfhdhytghd/HyprCapture) by gfhdhytghd, upstream of NiriCapture
- [Home Manager](https://github.com/nix-community/home-manager),
  [Helium flake](https://github.com/amaanq/helium-flake),
  [ReClip](https://github.com/averygan/reclip),
  [Proton-CachyOS](https://github.com/CachyOS/proton-cachyos),
  [Proton-GE](https://github.com/GloriousEggroll/proton-ge-custom),
  [WiVRn](https://github.com/WiVRn/WiVRn),
  [Bibata cursors](https://github.com/ful1e5/Bibata_Cursor),
  [Papirus icons](https://github.com/PapirusDevelopmentTeam/papirus-icon-theme),
  [Ghostty](https://ghostty.org)

## License

MIT for this repository's own files (see [LICENSE](LICENSE)).
`patches/inir-recorder-toggle.patch` modifies iNiR and is GPL-3.0 like iNiR.
Upstream projects keep their own licenses.
