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

  # Minimal PATH for agent shells: declared tool owners only, no interactive
  # shell or editor injection.
  agentPath = lib.concatStringsSep ":" [
    "${config.home.profileDirectory}/bin"
    "/run/current-system/sw/bin"
    "/nix/var/nix/profiles/default/bin"
    "/opt/homebrew/bin"
    "${config.home.homeDirectory}/.local/bin"
    "${config.home.homeDirectory}/.local/share/npm-global/node_modules/.bin"
    "${config.home.homeDirectory}/.local/share/dotnet-tools"
    "${config.home.homeDirectory}/src/btp/dotfiles/scripts"
    "/usr/bin"
    "/bin"
    "/usr/sbin"
    "/sbin"
  ];

  baseEnv = {
    BTP_AGENT_PATH = agentPath;
    SECRETSPEC_FILE = "${config.home.homeDirectory}/src/btp/dotfiles/secretspec.toml";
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

  programs.zsh = {
    enable = true;
    dotDir = "${config.xdg.configHome}/zsh";
    envExtra = ''
      ${builtins.readFile ../home/zsh/env.zsh}
      # Re-apply the current generation even under a long-lived parent.
      unset __HM_SESS_VARS_SOURCED
      . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
      typeset -U path
    '';
    profileExtra = builtins.readFile ../home/zsh/profile.zsh;
    initContent = builtins.readFile ../home/zsh/init.zsh;
    loginExtra = builtins.readFile ../home/zsh/login.zsh;
    logoutExtra = builtins.readFile ../home/zsh/logout.zsh;
    prezto = {
      enable = true;
      pmoduleDirs = [ "${config.home.homeDirectory}/.zprezto-contrib" ];
      editor.keymap = "emacs";
      pmodules = [
        "environment"
        "terminal"
        "editor"
        "history"
        "directory"
        "spectrum"
        "brew"
        "utility"
        "completion"
        "atuin"
        "kubectl"
        "starship"
        "hk"
        "gh"
        "npm"
        "flux"
        "op"
        "jj"
        "workmux"
        "podman"
        "history-substring-search"
        "autosuggestions"
        "gpg"
        "zsh-notify"
      ];
      extraConfig = ''
        zstyle ':notify:*' error-title "Command failed"
        zstyle ':notify:*' success-title "Command finished"
      '';
    };
  };

  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    enableZshIntegration = true;
    config.global.hide_env_diff = true;
  };
}
