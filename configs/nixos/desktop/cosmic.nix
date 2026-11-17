{ ... }:
{
  # COSMIC (epoch 1.5) を niri と併存させる。ログイン画面 (sddm) で
  # セッションを選ぶと起動する。cosmic-greeter は有効化せず sddm のまま。
  # 設定は ~/.config/cosmic に保存され、home-manager では管理しない。
  # Wayland 専用のため、GMA 4500 の kilimanjaro では使えない。
  services.desktopManager.cosmic.enable = true;
}
