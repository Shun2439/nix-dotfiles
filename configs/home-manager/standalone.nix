# Minimal home-manager configuration used by the `nix run .#emacs` /
# `nix run .#nvim` flake outputs.
#
# Only the editor modules are imported by the flake; host-specific modules are
# intentionally left out so the result can be built/run on any machine.
# DOOMLOCALDIR is rewritten at runtime by the flake wrapper (see packages.emacs
# in flake.nix), so these values only have to be valid at evaluation time.
{ ... }:
{
  home = {
    username = "shun";
    homeDirectory = "/home/shun";
    stateVersion = "24.11";
  };

  programs.home-manager.enable = true;
}
