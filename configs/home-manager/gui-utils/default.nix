{ pkgs, ... }:
{
  # アイコンテーマ。hicolor しか無いと 14x14 などのサイズ要求でアイコンが
  # 欠ける (DMS のネットワーク/キーボードアイコン等) ため Papirus を入れる。
  gtk = {
    enable = true;
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
  };

  home.packages = with pkgs; [
    adwaita-icon-theme # symbolic アイコンのフォールバック

    pcmanfm
    ranger
    nautilus

    loupe # image viewer
    vlc
    mpv

    shotcut
    gimp
    inkscape
    audacity

    kicad

    # flameshot

    rpi-imager

    kdePackages.kdeconnect-kde
    obsidian # unfree
    affine

    lmms
    tuxguitar

    obs-studio

    # Discord 1.0.146 はネイティブ Wayland だとスプラッシュで止まるため、
    # NIXOS_OZONE_WL を外して XWayland (xwayland-satellite) 経由の X11 で動かす。
    (pkgs.symlinkJoin {
      name = "discord-x11";
      paths = [ pkgs.discord ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/discord --unset NIXOS_OZONE_WL
        wrapProgram $out/bin/Discord --unset NIXOS_OZONE_WL
      '';
    })

    celestia
    kstars
    kdePackages.marble
  ];
}
