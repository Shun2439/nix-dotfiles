{ ... }:

{
  services.navidrome = {
    enable = true;
    openFirewall = false;
    settings = {
      MusicFolder = "/mnt/tank/music";
    };
  };
}
