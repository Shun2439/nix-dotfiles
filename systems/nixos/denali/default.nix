{
  config,
  pkgs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ../../../configs/nixos/core/nix.nix
    ../../../configs/nixos/core/tlp-desktop.nix
    ../../../configs/nixos/desktop/graphics.nix
    ../../../configs/nixos/nas/adguardhome.nix
    # HDD の SATA ケーブル到着まで以下は無効
    # (zfs.nix / samba-server.nix / immich.nix / navidrome.nix)
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 5;

  networking.hostId = "3c8fd9d7";
  boot.kernelParams = [
    "intel_iommu=on"
    "iommu=pt"
  ];
  hardware.cpu.intel.updateMicrocode = true;

  networking.hostName = "denali";
  networking.networkmanager.enable = true;
  networking.firewall = {
    enable = true;
    allowedUDPPorts = [ config.services.tailscale.port ];
    interfaces = {
      # AdGuard Home DNS (LAN の端末から使う。管理画面 3000 は Tailscale のみ)
      "eno1" = {
        allowedTCPPorts = [ 53 ];
        allowedUDPPorts = [ 53 ];
      };
      "tailscale0" = {
        allowedTCPPorts = [
          22
          53
          445
          2283
          3000
          4533
        ];
        allowedUDPPorts = [ 53 ];
      };
    };
  };

  time.timeZone = "Asia/Tokyo";
  i18n.defaultLocale = "en_US.UTF-8";

  users.users.shun = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "video"
      "render"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHwYrkwSaeEEOvtcaWRBkVzGjV0NiegZ8AY2GbTPMSmK shun2439@duck.com"
    ];
    shell = pkgs.fish;
    ignoreShellProgramCheck = true;
  };

  programs.fish.enable = true;

  # 公式 OpenCode の動的リンクバイナリを実行するため
  programs.nix-ld.enable = true;

  # ヘルスチェック用 CLI (smartd 本体は services.smartd で有効)
  environment.systemPackages = with pkgs; [
    smartmontools # smartctl: NVMe/HDD の SMART 詳細
    lm_sensors # sensors: CPU / NVMe / PCH の温度
    nvme-cli # nvme smart-log など
  ];

  services.openssh = {
    enable = true;
    openFirewall = false;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      X11Forwarding = false;
    };
  };

  services.tailscale.enable = true;

  # Tailscale exit node 用にパケット転送を有効化
  boot.kernel.sysctl = {
    "net.ipv4.ip_forward" = 1;
    "net.ipv6.conf.all.forwarding" = 1;
  };

  # Btrfs root (NVMe) の週次スクラブ
  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
  };
  services.smartd.enable = true;
  # fwupdmgr で BIOS / ファームウェアの更新候補を確認できる
  services.fwupd.enable = true;
  services.journald.extraConfig = "Storage=persistent";

  zramSwap.enable = true;

  system.stateVersion = "26.11";
}
