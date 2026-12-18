# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  config,
  pkgs,
  lib,
  ...
}:

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./niri-egpu.nix
    ../../../configs/nixos/desktop/cosmic.nix
    ../../../configs/nixos/desktop/fcitx5.nix
    ../../../configs/nixos/desktop/fonts.nix
    ../../../configs/nixos/desktop/graphics.nix
    ../../../configs/nixos/desktop/nvidia.nix
    ../../../configs/nixos/samba.nix
    ../../../configs/nixos/core/appimage.nix
    ../../../configs/nixos/core/nix-ld.nix
    ../../../configs/nixos/core/nix.nix
    ../../../configs/nixos/core/storage.nix
    ../../../configs/nixos/core/docker.nix
    ../../../configs/nixos/core/secrets.nix
  ];

  # Bootloader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  boot.loader.systemd-boot.extraEntries = {
    "windows.conf" = ''
      title Windows 11
      efi /EFI/Microsoft/Boot/bootmgfw.efi
    '';
  };

  # Fujitsu BIOS の IgfxSsdt が eDP の VDD (VDDE) を勝手に落としてしまう
  # AML バグへの対策。VDDE 操作を削除した SSDT を initrd 経由で上書きする
  # (詳細は ./acpi/IgfxSsdt.dsl の先頭コメント)。ACPI_TABLE_UPGRADE は
  # カーネル既定で有効。
  boot.initrd.prepend = lib.mkOrder 2 [ "${pkgs.callPackage ./acpi { }}" ];

  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 4096;
    }
  ];

  # 15GB RAM でローカルLLM (llama.cpp) を動かすときの保険
  zramSwap = {
    enable = true;
    memoryPercent = 25;
  };

  # --- メモリ枯渇で OS ごと固まる対策 ---
  #
  # Brave で RAM + swap (zram 3.8G + swapfile 4G) を使い切ると reclaim が
  # 進まなくなり、OOM killer も動けないまま OS が応答しなくなる
  # (= 電源長押ししかない) ことがあるため、二段構えで守る。
  #
  # 1) 詰まっても復帰できるようにする。
  #    systemd の 50-default.conf が kernel.sysrq = 16 (sync のみ) を設定して
  #    いるので、既定では Alt+SysRq+f (OOM killer) も REISUB も効かない。
  boot.kernel.sysctl."kernel.sysrq" = 1;

  # 2) 限界に達する前に earlyoom に Brave を落とさせる。
  #    systemd-oomd と二重に動かすとどちらが撃つか読めないので oomd は無効化。
  #    (oomd は user.slice を既定で管理しないため、これまで何もしていなかった)
  services.earlyoom = {
    enable = true;
    # 閾値は「user 空間 ≈ 14GiB / swap 7.8GiB」に対する割合。
    # 両方下回ったときだけ発動する (片方だけでは動かない)。
    freeMemThreshold = 12; # available < 約 1.7GiB で SIGTERM
    freeMemKillThreshold = 6; # < 約 0.85GiB で SIGKILL
    freeSwapThreshold = 8; # free swap < 約 620MiB で SIGTERM
    freeSwapKillThreshold = 4; # < 約 310MiB で SIGKILL
    enableNotifications = true; # 何が落ちたかデスクトップ通知で分かる
    extraArgs = [
      # NOTE: `-g` (プロセスグループごと kill) は使わない。
      # niri は子プロセスを自分と同じ PGID で起動するため
      # (例: wezterm-gui の PGID = niri の PID)、-g だとセッションごと死ぬ。
      "--prefer"
      "(^|/)(brave|chrome|chromium)$"
      "--avoid"
      "(^|/)(niri|dms|quickshell|systemd|sshd|sddm|emacs)$"
    ];
  };
  systemd.oomd.enable = false;

  # Btrfs の週次スクラブ (サイレントなデータ化け・SSD 劣化の早期発見)
  services.btrfs.autoScrub = {
    enable = true;
    interval = "weekly";
  };

  # サスペンドの方式を変える
  # boot.kernelParams = [ "mem_sleep_default=deep" ]; # 変化しなかった

  networking.hostName = "manaslu"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  networking.networkmanager.wifi.macAddress = "permanent";

  # Enable network manager applet
  programs.nm-applet.enable = true;

  # iPhone の USB テザリング
  # ipheth が iPhone 用の Ethernet NIC (enx...) を提供し、
  # NetworkManager が DHCP で自動接続する。usbmuxd はペアリング (信頼) 用。
  boot.kernelModules = [ "ipheth" ];
  services.usbmuxd.enable = true;

  hardware.bluetooth.enable = true;

  # Set your time zone.
  time.timeZone = "Asia/Tokyo";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "ja_JP.UTF-8";
    LC_IDENTIFICATION = "ja_JP.UTF-8";
    LC_MEASUREMENT = "ja_JP.UTF-8";
    LC_MONETARY = "ja_JP.UTF-8";
    LC_NAME = "ja_JP.UTF-8";
    LC_NUMERIC = "ja_JP.UTF-8";
    LC_PAPER = "ja_JP.UTF-8";
    LC_TELEPHONE = "ja_JP.UTF-8";
    LC_TIME = "ja_JP.UTF-8";
  };

  # Enable the X11 windowing system.
  services.xserver.enable = true;

  # Enable the LXQT Desktop Environment.
  # services.xserver.displayManager.lightdm.enable = true;
  # services.xserver.desktopManager.lxqt.enable = true;

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "jp,se";
    variant = "";
    options = "grp:win_space_toggle";
  };

  # Enable CUPS to print documents.
  services.printing = {
    enable = true;
    drivers = with pkgs; [
      epson-escpr2
      cnijfilter2
    ];
  };

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    #jack.enable = true;

    # use the example session manager (no others are packaged yet so this is enabled by default,
    # no need to redefine it in your config for now)
    #media-session.enable = true;
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.xserver.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.shun = {
    isNormalUser = true;
    description = "Shun";
    extraGroups = [
      "networkmanager"
      "wheel"
      "docker"
      "lp"
      "scanner"
      "input"
      "video" # /dev/dri access for Vulkan (llama.cpp)
      "render"
    ];
    packages = with pkgs; [
      #  thunderbird
    ];

    shell = pkgs.fish;
    ignoreShellProgramCheck = true;
  };
  xdg = {
    portal = {
      enable = true;
      extraPortals = [
        pkgs.xdg-desktop-portal-gtk
      ];
      config = {
        common = {
          default = [ "gtk" ];
          # "org.freedesktop.impl.portal.FileChooser" = [ "gnome" ];
        };
        niri = {
          default = lib.mkForce [ "gtk" ];
          "org.freedesktop.impl.portal.ScreenCast" = [ "gnome" ];
        };
      };
    };
  };
  programs.niri.enable = true;
  # Install firefox.
  # programs.firefox.enable = true; # Use HM, for Rustfinity

  # List packages installed in system profile. To search, run:
  # $ nix search wget
  environment.systemPackages = with pkgs; [
    #  vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    #  wget
    cloudflare-warp

    # sddm-astronaut
    # catppuccin-sddm-corners
    (catppuccin-sddm.override {
      flavor = "mocha";
      accent = "mauve";
      # font  = "Noto Sans";
      # font = "JetBrainsMono Nerd Font";
      # font = "Moralerspace Argon HW";
      font = "Moralerspace Neon HW";
      # fontSize = "9";
      # background = "${./wallpaper.png}";
      loginBackground = true;
    })

    rclone # for gdrive
    # comma は home-manager の programs.nix-index-database.comma で入れる
    # (nix-index の DB を参照するラップ版)。
    # SDDM greeter (weston) がカーソルを描画できるよう、カーソルテーマを
    # system-wide にも入れる。home-manager の shun ユーザーには既に入っているが、
    # greeter は sddm ユーザーで動くため /run/current-system/sw/share/icons に必要。
    oreo-cursors-plus
    # iPhone のペアリング確認用 (idevicepair pair / ideviceinfo)
    libimobiledevice
    # niri が PATH から自動起動する XWayland。X11 専用アプリ (Discord 等) 用。
    # 素の xwayland は niri では起動されないため使わない。
    xwayland-satellite
  ];
  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  services.openssh.enable = true;

  services.logind = {
    # lidSwitch = "ignore";
    settings.Login = {
      # 蓋を閉じたらロックする (サスペンドはしないので計算は継続する)
      HandleLidSwitch = "lock";
      HandleLidSwitchExternalPower = "lock";
      # サスペンド自体を無効化したい場合
      # AllowSuspend = "no";
    };
  };

  # DMS ロック画面用の PAM サービス。
  # 未指定だと ~/.local/state/dms/pam/dankshell の生成物に依存するため、
  # システム側の /etc/pam.d/dankshell を用意しておく。
  security.pam.services.dankshell = { };

  services.hardware.bolt.enable = true;

  services.tailscale.enable = true;

  systemd.services.warp-svc = {
    enable = true;
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.cloudflare-warp}/bin/warp-svc";
    };
  };

  services.displayManager.sddm = {
    enable = true;
    wayland.enable = true;
    theme = "catppuccin-mocha-mauve";

    settings = {
      Users = {
        RememberLastUser = true;
        DefaultUser = "shun";
      };
      Theme = {
        # greeter 起動前に XCURSOR_THEME/SIZE を設定する。これを設定しないと
        # weston が "default" (実体なし) にフォールバックし、カーソルが表示されない。
        CursorTheme = "oreo_spark_black_bordered_cursors";
        CursorSize = 24;
      };
    };
  };

  # btrfs 固有の設定のみホストに残す (enable は core/docker.nix)
  virtualisation.docker.storageDriver = "btrfs";

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  networking.firewall = {
    enable = true;
    trustedInterfaces = [ "tailscale0" ];
    allowedUDPPorts = [ config.services.tailscale.port ];
  };

  services.power-profiles-daemon.enable = true;

  # DMS の Settings → Users (ユーザー一覧・アイコン) 用
  services.accounts-daemon.enable = true;

  services.upower.enable = true;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It‘s perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.11"; # Did you read the comment?
}
