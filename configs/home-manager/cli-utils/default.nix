{
  pkgs,
  inputs,
  ...
}:
{
  home.packages = with pkgs; [
    bat
    # z
    fd
    ripgrep
    grc

    fzf

    jq

    texlive.combined.scheme-full
    # texlive.jlreq
    # texlivePackages.jlreq

    devenv

    # moc

    # GitHub CLI (without extensions for now)
    gh
    ghq

    presenterm

    chafa

    terminaltexteffects

    fortune
    toilet
    qrencode

    rip2

    # Kubernetes
    kubectl
    kind

    inputs.late-sh.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];

  programs = {
    zoxide = {
      enable = true;
      enableFishIntegration = true;
      # replace cd
      options = [
        "--cmd cd"
      ];
    };

    direnv = {
      enable = true;
      nix-direnv.enable = true;
      silent = true;
    };

    # 週次ビルド済み DB を使う nix-index。`nix-locate` と、fish の
    # `fish_command_not_found` 経由の候補表示が有効になる。
    # 注意: nix-index を home.packages に直接入れると wrapper と衝突する。
    nix-index.enable = true;
    nix-index-database.comma.enable = true;

    lsd = {
      enable = true;
      enableFishIntegration = true;
      enableBashIntegration = true;

      settings = {
        color = {
          theme = "custom";
        };
      };
    };
  };

  home.file = {
    ".config/lsd/colors.yaml".text = ''
      user: "#cba6f7"
      group: "#b4befe"
      permission:
        read: "#a6e3a1"
        write: "#f9e2af"
        exec: "#eba0ac"
        exec-sticky: "#cba6f7"
        no-access: "#a6adc8"
        octal: "#94e2d5"
        acl: "#94e2d5"
        context: "#89dceb"
        date:
          hour-old: "#94e2d5"
          day-old: "#89dceb"
          older: "#74c7ec"
        size:
          none: "#a6adc8"
          small: "#a6e3a1"
          medium: "#f9e2af"
          large: "#fab387"
        inode:
          valid: "#f5c2e7"
          invalid: "#a6adc8"
        links:
          valid: "#f5c2e7"
          invalid: "#a6adc8"
        tree-edge: "#bac2de"
        git-status:
          default: "#cdd6f4"
          unmodified: "#a6adc8"
          ignored: "#a6adc8"
          new-in-index: "#a6e3a1"
          new-in-workdir: "#a6e3a1"
          typechange: "#f9e2af"
          deleted: "#f38ba8"
          renamed: "#a6e3a1"
          modified: "#f9e2af"
          conflicted: "#f38ba8"
    '';

    # fish 補完をビルド時に生成する (niri.fish と同じ方式)
    ".config/fish/completions/kubectl.fish".text = builtins.readFile (
      pkgs.runCommand "kubectl-fish-completions" { } ''
        ${pkgs.kubectl}/bin/kubectl completion fish > $out
      ''
    );
    ".config/fish/completions/kind.fish".text = builtins.readFile (
      pkgs.runCommand "kind-fish-completions" { } ''
        ${pkgs.kind}/bin/kind completion fish > $out
      ''
    );
  };
}
