# Atlassian Teamwork Graph CLI (closed-source vendor binary). No Homebrew,
# npm, crates or nixpkgs channel exists; the vendor publishes a checksummed
# binary for each platform. Checksums match the vendor's published hashes.
{ pkgs }:
let
  sources = {
    aarch64-darwin = {
      url = "https://teamwork-graph.atlassian.com/cli/twg-darwin-arm64-v1.4.6";
      hash = "sha256-6VuShal/PXmkrhEiJkpD9yUidAlE3i3I/xuSN2QYkm0=";
    };
    x86_64-linux = {
      url = "https://teamwork-graph.atlassian.com/cli/twg-linux-x64-v1.4.6";
      hash = "sha256-KJ6AT/rlT+lY0L4+qDdNyAan40HTzzTl/sqBrQwfQb8=";
    };
  };
  source =
    sources.${pkgs.stdenv.hostPlatform.system}
      or (throw "twg: unsupported platform ${pkgs.stdenv.hostPlatform.system}");
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "twg";
  version = "1.4.6";
  src = pkgs.fetchurl { inherit (source) url hash; };
  dontUnpack = true;
  dontStrip = true;
  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/twg"
    runHook postInstall
  '';
  meta = {
    description = "Atlassian Teamwork Graph CLI";
    homepage = "https://teamwork-graph.atlassian.com/";
    license = pkgs.lib.licenses.unfree;
    sourceProvenance = [ pkgs.lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources;
  };
}
