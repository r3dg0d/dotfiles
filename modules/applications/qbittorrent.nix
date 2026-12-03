# qBittorrent: BitTorrent client (Qt GUI).
{ config, lib, pkgs, ... }:
{
  environment.systemPackages = with pkgs; [ qbittorrent ];
}
