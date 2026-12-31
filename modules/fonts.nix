{ pkgs, lib, ... }:

let
  apple-sf-fonts = pkgs.stdenvNoCC.mkDerivation {
    pname = "apple-sf-fonts";
    version = "27.3";

    srcs = [
      (pkgs.fetchurl {
        name = "SF-Compact.dmg";
        url = "https://devimages-cdn.apple.com/design/resources/download/SF-Compact.dmg";
        hash = "sha256-R2AE8EJpRIDKRlar5JNrJ1mOPVhCYViiCWGSeiIRutI=";
      })
      (pkgs.fetchurl {
        name = "SF-Pro.dmg";
        url = "https://devimages-cdn.apple.com/design/resources/download/SF-Pro.dmg";
        hash = "sha256-W5FliCV8KIw7PISpE96NUmipbppqCYofjZFgQodGBcY=";
      })
    ];

    nativeBuildInputs = [
      pkgs._7zz
      pkgs.xar
      pkgs.gzip
      pkgs.cpio
    ];

    unpackPhase = ''
      runHook preUnpack
      mkdir -p work
      for dmg in $srcs; do
        sub="$PWD/work/$(basename "$dmg")"
        mkdir -p "$sub"
        7zz x -bd "$dmg" -o"$sub" -y >/dev/null
        for pkg in "$sub"/*.pkg; do
          mkdir -p "$pkg.xar"
          (cd "$pkg.xar" && xar -xf "$pkg")
          for payload in "$pkg.xar"/*.pkg/Payload; do
            mkdir -p "$payload.out"
            (cd "$payload.out" && gzip -dc "$payload" | cpio -idm 2>/dev/null)
          done
        done
      done
      runHook postUnpack
    '';

    installPhase = ''
      runHook preInstall
      mkdir -p $out/share/fonts/opentype $out/share/fonts/truetype
      find work -path '*/Library/Fonts/*.otf' -exec cp -f {} $out/share/fonts/opentype/ \;
      find work -path '*/Library/Fonts/*.ttf' -exec cp -f {} $out/share/fonts/truetype/ \;
      runHook postInstall
    '';

    meta = {
      description = "Apple San Francisco (SF Compact & SF Pro: Rounded, Display, and Text) fonts";
      homepage = "https://developer.apple.com/fonts/";
      license = lib.licenses.unfree;
      platforms = lib.platforms.all;
    };
  };
in
{
  fonts.packages = [ apple-sf-fonts ];
}
