# Home Manager module shared by darwinConfigurations.home/.work and the
# standalone devcontainer configuration.
{ profile }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  packages = import ./packages.nix { inherit pkgs; };
  baseEnv = {
    EDITOR = "code";
    # Package-manager pins (package.json + Renovate) own opencode's version.
    OPENCODE_DISABLE_AUTOUPDATE = "true";
    # Preserve a pre-set endpoint, otherwise default to the local collector.
    OTEL_EXPORTER_OTLP_ENDPOINT = "\${OTEL_EXPORTER_OTLP_ENDPOINT:-http://localhost:4318}";
    OTEL_EXPORTER_OTLP_PROTOCOL = "http/protobuf";
    OTEL_EXPORTER_OTLP_TIMEOUT = "500";
  };
  homeEnv = {
    HOLODECK_SSL_CERT_PATH = "/Users/jonno/holodeck-localhost.pem";
    HOLODECK_SSL_KEY_PATH = "/Users/jonno/holodeck-localhost-key.pem";
  };
  workEnv = {
    DOCKER_HOST = "unix:///var/run/docker.sock";
    TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE = "/var/run/docker.sock";
    TESTCONTAINERS_RYUK_PRIVILEGED = "true";
    # dotnet-tools shims find the Nix SDK runtime through DOTNET_ROOT.
    DOTNET_ROOT = "${pkgs.dotnet-sdk_11}/share/dotnet";
  };
  profileEnv =
    if profile == "home" then
      homeEnv
    else if profile == "work" then
      workEnv
    else
      { };
  devcontainerPackages = with pkgs; [
    bash
    coreutils
    git
  ];
in
{
  imports = [
    (import ./dotfiles.nix { inherit profile; })
  ];

  home.stateVersion = "26.05";

  home.packages =
    packages.packagesFor profile ++ (if profile == "devcontainer" then devcontainerPackages else [ ]);

  home.sessionVariables = baseEnv // profileEnv;

  home.sessionPath = [
    "${config.home.profileDirectory}/bin"
    "/run/current-system/sw/bin"
    "$HOME/.nix-profile/bin"
    "$HOME/.local/share/npm-global/node_modules/.bin"
    "$HOME/.local/share/dotnet-tools"
  ];

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };
}
