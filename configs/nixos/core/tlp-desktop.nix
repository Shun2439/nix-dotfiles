{ ... }:
{
  services.tlp = {
    enable = true;
    settings = {
      # 24/7 の DNS/NAS 用途なので、アイドル電力重視
      CPU_SCALING_GOVERNOR_ON_AC = "powersave";
      CPU_ENERGY_PERF_POLICY_ON_AC = "power";

      # SATA の省電力（HDD 追加後も有効）
      SATA_LINKPWR_ON_AC = "med_power_with_dipm";

      # 未使用 USB の自動サスペンド
      USB_AUTOSUSPEND = 1;
    };
  };
}
