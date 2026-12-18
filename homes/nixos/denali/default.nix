{ pkgs, ... }:
{
  imports = [
    ../../../configs/home-manager/fish
    ../../../configs/home-manager/starship
    ../../../configs/home-manager/fzf
    ../../../configs/home-manager/atuin
    ../../../configs/home-manager/eza

    ../../../configs/home-manager/git
    ../../../configs/home-manager/lazygit
    ../../../configs/home-manager/gpg
    ../../../configs/home-manager/ssh
  ];

  # NAS 向けの最小構成。共有の cli-utils は texlive / devenv / late-sh まで
  # 引き込むため、ここでは必要なものだけを入れる。
  home.packages = with pkgs; [
    bat
    fd
    ripgrep
    grc
    jq
    gh
    ghq
  ];

  programs.zoxide = {
    enable = true;
    enableFishIntegration = true;
    options = [
      "--cmd cd"
    ];
  };

  # 週次ビルド済み DB を使う nix-index。`nix-locate` と、fish の
  # `fish_command_not_found` 経由の候補表示が有効になる。
  programs.nix-index.enable = true;
  programs.nix-index-database.comma.enable = true;

  home = {
    username = "shun";
    homeDirectory = "/home/shun";
    stateVersion = "24.11";
  };
}
