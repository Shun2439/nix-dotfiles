{
  config,
  pkgs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ../../../configs/nixos/core/nix.nix
    ../../../configs/nixos/desktop/graphics.nix
    ../../../configs/nixos/nas/zfs.nix
    ../../../configs/nixos/nas/samba-server.nix
    ../../../configs/nixos/nas/immich.nix
    ../../../configs/nixos/nas/adguardhome.nix
    ../../../configs/nixos/nas/navidrome.nix
  ];

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.systemd-boot.configurationLimit = 5;

  networking.hostId = "3c8fd9d7";
  boot.kernelParams = [
    "intel_iommu=on"
    "iommu=pt"
  ];
  boot.extraModprobeConfig = "options zfs zfs_arc_max=8589934592";
  hardware.cpu.intel.updateMicrocode = true;

  networking.hostName = "denali";
  networking.networkmanager.enable = true;
  networking.firewall = {
    enable = true;
    allowedUDPPorts = [ config.services.tailscale.port ];
    interfaces."tailscale0".allowedTCPPorts = [
      22
      445
      2283
      3000
      4533
    ];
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

  services.zfs.autoScrub.enable = true;
  # Btrfs root (NVMe) の週次スクラブ
  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
  };
  services.smartd.enable = true;
  services.journald.extraConfig = "Storage=persistent";

  zramSwap.enable = true;

  system.stateVersion = "26.11";
}
