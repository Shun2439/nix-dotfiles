{ config, lib, ... }:
{
  # sops-nix: 暗号化した秘密を git 管理下に置き、activation 時に
  # /run/secrets/<name> へ展開する。
  #
  # 復号鍵はホストの SSH 鍵 (/etc/ssh/ssh_host_ed25519_key) を使う。
  # 再インストールでホスト鍵が変わると復号できなくなるので、復旧用の
  # ユーザー鍵を .sops.yaml の recipient に必ず入れておくこと。
  sops = {
    defaultSopsFile = ../../../secrets/manaslu.yaml;
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    # ホスト鍵が読めない状況でも activation が失敗しないよう、復旧用の
    # ユーザー鍵も identity として渡す (~/.config/sops/age/keys.txt)。
    age.keyFile = "/home/shun/.config/sops/age/keys.txt";

    # CIFS のマウントオプションで参照する。既定の配置は /run/secrets/smb-secrets。
    secrets."smb-secrets" = {
      owner = "root";
      mode = "0400";
    };
  };

  # samba.nix 側の既定 (/etc/nixos/smb-secrets) を sops 管理の path に差し替える。
  my.samba.credentialsFile = lib.mkForce config.sops.secrets."smb-secrets".path;
}
