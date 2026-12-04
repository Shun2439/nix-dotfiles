{ pkgs, lib, ... }:
let
  # ログイン時に eGPU を検出し、niri の描画 GPU を決める include を生成する。
  #
  # niri の既定の描画 GPU は udev の primary GPU (= iGPU) で、起動時にしか
  # 選ばれない。外部モニタを eGPU 側に挿したまま iGPU 描画にすると、外部の
  # フレームを毎フレーム TB3 越しにコピーすることになりカクつく。
  # そこで「NVIDIA のカードに connected な出力がある」場合だけ eGPU を
  # 描画 GPU にし、それ以外は既定 (iGPU) のままにする。
  #
  # PCI アドレスはエンクロージャや TB ポートで変わる (03:00.0 ⇔ 2d:00.0)
  # ため、sysfs から毎回解決して by-path を書く。
  selectGpu = pkgs.writeShellApplication {
    name = "niri-select-gpu";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      set -eu

      conf="$HOME/.config/niri/gpu.kdl"
      mkdir -p "$(dirname "$conf")"

      node=""
      for card in /sys/class/drm/card[0-9]*; do
        # connector ディレクトリ (card0-DP-3 など) は device/vendor を
        # 持たないので、ここで cardN だけに絞られる。
        [ -e "$card/device/vendor" ] || continue
        [ "$(cat "$card/device/vendor")" = "0x10de" ] || continue

        connected=false
        for status in "$card"/card*-*/status; do
          [ -e "$status" ] || continue
          if [ "$(cat "$status")" = "connected" ]; then
            connected=true
          fi
        done
        [ "$connected" = true ] || continue

        pci="$(basename "$(readlink -f "$card/device")")"
        candidate="/dev/dri/by-path/pci-$pci-render"
        if [ -e "$candidate" ]; then
          node="$candidate"
          break
        fi
      done

      tmp="$conf.tmp"
      if [ -n "$node" ]; then
        printf 'debug {\n    render-drm-device "%s"\n}\n' "$node" > "$tmp"
      else
        : > "$tmp"
      fi
      mv "$tmp" "$conf"

      echo "niri render GPU: ''${node:-auto (iGPU)}" >&2
    '';
  };

  # niri-session の直前に検出を挟む。niri 本体と systemd ユニット、
  # wayland-sessions の desktop ファイルはそのまま引き継ぐ。
  niri = pkgs.symlinkJoin {
    name = "niri-egpu";
    paths = [ pkgs.niri ];
    # services.displayManager.sessionPackages の型チェックに必要。
    inherit (pkgs.niri) providedSessions;
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm $out/bin/niri-session
      makeWrapper ${pkgs.niri}/bin/niri-session $out/bin/niri-session \
        --run '${lib.getExe selectGpu}'
    '';
  };
in
{
  programs.niri.package = niri;
}
