{ ... }:

{
  services.samba = {
    enable = true;
    openFirewall = false;
    settings = {
      global = {
        "server min protocol" = "SMB3";
        "server signing" = "mandatory";
        "server smb encrypt" = "required";
        "map to guest" = "never";
        "bind interfaces only" = "yes";
        "interfaces" = "lo tailscale0 enp0s31f6";
        "hosts allow" = "192.168.0.0/16 100.64.0.0/10";
        "hosts deny" = "0.0.0.0/0";
      };

      forPi = {
        path = "/mnt/tank/forPi";
        browseable = "yes";
        "read only" = "no";
        "valid users" = "shun";
        "create mask" = "0660";
        "directory mask" = "0770";
      };

      shared = {
        path = "/mnt/tank/shared";
        browseable = "yes";
        "read only" = "no";
        "valid users" = "shun";
        "create mask" = "0660";
        "directory mask" = "0770";
      };
    };
  };
}
