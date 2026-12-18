{ ... }:

{
  services.immich = {
    enable = true;
    mediaLocation = "/mnt/tank/photos";
    accelerationDevices = [ "/dev/dri/renderD128" ];
    machine-learning.enable = true;
    database.enable = true;
    redis.enable = true;
    openFirewall = false;
  };
}
