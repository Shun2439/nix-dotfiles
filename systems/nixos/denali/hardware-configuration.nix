# NOTE: This file is a placeholder.
# Replace it with the output of `nixos-generate-config` on the target
# EliteDesk 800 G5 TWR before installing or booting this host.
# The OS NVMe is formatted as btrfs (subvol=@) to match manaslu.
{ lib, ... }:

{
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "btrfs";
    options = [
      "subvol=@"
      "compress=zstd:3"
    ];
  };

  fileSystems."/boot" = {
    device = "/dev/disk/by-label/ESP";
    fsType = "vfat";
  };

  networking.useDHCP = lib.mkDefault true;
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
