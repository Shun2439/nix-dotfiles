{ pkgs }:
pkgs.stdenvNoCC.mkDerivation {
  pname = "manaslu-acpi-override";
  version = "1";

  src = ./IgfxSsdt.dsl;

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  nativeBuildInputs = [
    pkgs.acpica-tools
    pkgs.cpio
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p kernel/firmware/acpi
    cp "$src" IgfxSsdt.dsl
    iasl -sa IgfxSsdt.dsl
    cp IgfxSsdt.aml kernel/firmware/acpi/
    find kernel -print0 | cpio --null -H newc --create > "$out"

    runHook postInstall
  '';
}
