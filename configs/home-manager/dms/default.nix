{ inputs, pkgs, ... }:
let
  # DMS flake 自身の nixpkgs pin でビルドされたパッケージを使う。
  # このリポジトリの nixpkgs は quickshell 0.3.0 で、DMS 2.x が要求する
  # 0.3.2 より古いため (follows すると QML 側の API が足りない)。
  system = pkgs.stdenv.hostPlatform.system;
  dmsPkgs = inputs.dms.packages.${system};
  # quickshell も DMS 側の nixpkgs pin (0.3.2) から取る。
  # inputs.dms.packages.quickshell は deprecated warning が出るため inputs を直接見る。
  dmsNixpkgs = inputs.dms.inputs.nixpkgs.legacyPackages.${system};
in
{
  programs.dank-material-shell = {
    enable = true;

    package = dmsPkgs.dms-shell;
    quickshell.package = dmsNixpkgs.quickshell;

    # niri.service に紐付けて systemd user service として起動する
    # (niri の spawn-at-startup からは起動しない)。
    systemd = {
      enable = true;
      target = "niri.service";
    };

    # niri 連携モジュール (inputs.dms.homeModules.niri) は import していない。
    # あれは niri-flake 前提で config.lib.niri を参照するうえ、既定で
    # ~/.config/niri/config.kdl を生成して home-manager と衝突するため。
    # キーバインドと起動は configs/home-manager/niri 側で管理する。

    # matugen が GTK/Qt の設定を書き換えるため、まずは無効。
    # 設定は GUI (~/.config/dms/settings.json) で行い、固まったら
    # programs.dank-material-shell.settings に移す。
    enableDynamicTheming = false;

    # khal/vdirsyncer を引き込むので無効化 (カレンダー同期は使っていない)
    enableCalendarEvents = false;
  };

  # DMS レジストリの Catppuccin テーマを Nix 管理で配置する。
  # 出典: github:duxlabs-dev/dux-plugin-registry @ e9b4bf34
  #       themes/catppuccin/{theme.json,wcag.json}
  # DMS は theme.json の存在だけで「インストール済み」と判定するので、
  # 手動配置でも Settings → Theme の一覧に出る。テーマの選択自体は GUI で行う。
  xdg.configFile = {
    # GUI から先にテーマを入れていると既存ファイルと衝突するため force で置き換える
    "dms/themes/catppuccin/theme.json" = {
      source = ./themes/catppuccin/theme.json;
      force = true;
    };
    "dms/themes/catppuccin/wcag.json" = {
      source = ./themes/catppuccin/wcag.json;
      force = true;
    };
  };
}
