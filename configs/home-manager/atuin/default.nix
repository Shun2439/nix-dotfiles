{ ... }:
{
  programs.atuin = {
    enable = true;
    enableFishIntegration = true;

    settings = {
      enter_accept = false;
      auto_sync = true;
      sync_frequency = "5m";
    };
    forceOverwriteSettings = true;
  };
}
