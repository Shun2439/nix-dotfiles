{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.my.samba;
  automount_opts = "x-systemd.automount,noauto,x-systemd.idle-timeout=60,x-systemd.device-timeout=5s,x-systemd.mount-timeout=5s";
in
{
  options.my.samba.credentialsFile = lib.mkOption {
    type = lib.types.str;
    default = "/etc/nixos/smb-secrets";
    description = ''
      CIFS の認証情報ファイル。sops-nix 管理下のホストでは
      config.sops.secrets."smb-secrets".path を差す。
    '';
  };

  config = {
    fileSystems."/mnt/forPi" = {
      device = "//100.116.42.31/forPi";
      fsType = "cifs";
      options = [ "${automount_opts},credentials=${cfg.credentialsFile}" ];
    };
    fileSystems."/mnt/shared" = {
      device = "//100.116.42.31/shared";
      fsType = "cifs";
      options = [ "${automount_opts},credentials=${cfg.credentialsFile}" ];
    };

    # https://discourse.nixos.org/t/cant-mount-samba-share-as-a-user/49171/5
    security.wrappers."mount.cifs" = {
      program = "mount.cifs";
      source = "${lib.getBin pkgs.cifs-utils}/bin/mount.cifs";
      owner = "root";
      group = "root";
      setuid = true;
    };
  };
}
