# External / removable drives in Nautilus (Files): GVFS + udisks2.
# Mounts exFAT/NTFS USB media without root. Polkit is already enabled in
# configuration.nix and prompts/authorises the unprivileged mount;
# udisks2 is the system daemon that actually mounts under /run/media/$USER.
{ config, lib, pkgs, ... }:
{
  # Nautilus volume sidebar / trash / MTP / network mounts.
  services.gvfs.enable = true;

  # Privileged removable-media daemon (system D-Bus service). Without
  # this, gvfs-udisks2-volume-monitor runs but sees nothing and
  # `udisksctl mount` fails with "Error looking up object for device".
  services.udisks2.enable = true;

  # Already true in configuration.nix; repeated so this module is
  # self-contained (polkit is what lets a desktop user mount via udisks).
  security.polkit.enable = true;

  # Filesystems for removable media. The 7.x kernel already carries
  # ntfs3 (CONFIG_NTFS3_FS=m) and exfat (CONFIG_EXFAT_FS=m); listing
  # them here makes NixOS include the modules/userspace helpers.
  boot.supportedFilesystems = [ "ntfs" "exfat" ];

  environment.systemPackages = with pkgs; [
    gvfs        # gvfsd + volume monitors (also pulled in by services.gvfs)
    udisks      # udisksctl
    glib        # gio
    ntfs3g      # NTFS FUSE driver + ntfsfix (fallback / repair)
    exfatprogs  # exFAT mkfs/fsck helpers
  ];
}
