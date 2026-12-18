{ ... }:

{
  # The pool is created after the first boot. `nofail` keeps the system
  # bootable while the pool does not exist yet.
  fileSystems."/mnt/tank/photos" = {
    device = "tank/photos";
    fsType = "zfs";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
    ];
  };

  fileSystems."/mnt/tank/music" = {
    device = "tank/music";
    fsType = "zfs";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
    ];
  };

  fileSystems."/mnt/tank/shared" = {
    device = "tank/shared";
    fsType = "zfs";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
    ];
  };

  fileSystems."/mnt/tank/forPi" = {
    device = "tank/forPi";
    fsType = "zfs";
    options = [
      "nofail"
      "x-systemd.device-timeout=5s"
    ];
  };
}
