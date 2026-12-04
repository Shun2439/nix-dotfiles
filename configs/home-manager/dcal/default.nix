{ inputs, pkgs, ... }:
let
  # dcal flake 自身の nixpkgs pin でビルドされたパッケージを使う。
  # このリポジトリの nixpkgs は go 1.27rc2 で、dcal が要求する go 1.27.3
  # より古いため (DMS の quickshell 問題と同じ構図)。
  system = pkgs.stdenv.hostPlatform.system;
in
{
  # Dux Calendar (dcal) — DMS の Todo Planner / カレンダーカードのバックエンド。
  #
  # DMS 自身はタスク/カレンダーの同期処理を持たず、Unix socket 経由で dcal の
  # デーモンに接続する (calendarBackend = "dankcal"。既定 "auto" なので dcal が
  # 起動していれば自動で切り替わる)。dcal が Google Tasks / Google Calendar /
  # Microsoft To Do / CalDAV / iCloud を双方向同期する。
  #
  # 初回セットアップ (要手動・OAuth のため対話必須):
  #   dcal account add google
  #     → ブラウザで Google ログイン。Tasks と Calendar のスコープが付く。
  #   その他: dcal account add microsoft / add caldav / add local <dir>
  #
  # 接続確認:
  #   dcal account list
  #   dcal ipc accounts.list
  #
  # DMS 側は Settings → Time → Calendar backend が "Auto" のままでよい
  # (dcal を検出して dankcal を選択する)。タスクの既定リストは
  # Settings → Time → Default task list で選べる。
  programs.dank-calendar = {
    enable = true;

    package = inputs.dcal.packages.${system}.dankcalendar;

    systemd = {
      enable = true;
      # DMS と同じく niri セッションに紐付ける (niri 起動で dcal も起動、
      # niri 終了で停止)。niri-flake を使っていないため wayland.systemd.target
      # は存在せず、明示指定が必要。
      target = "niri.service";
    };
  };
}
