# nix-darwin system state shared by the home and work profiles.
{ config, lib, pkgs, profile, ... }:
let
  homebrew = import ./homebrew.nix { };
  profileBrew = if profile == "home" then homebrew.home else homebrew.work;

  # Determinate Nix owns the daemon and /etc/nix/nix.conf. The module sets
  # nix.enable = false and writes /etc/nix/nix.custom.conf and
  # /etc/determinate/config.json from these settings.
  determinateCfg = {
    enable = true;
    shellCompletions.enable = false;
    customSettings = {
      auto-optimise-store = true;
    };
    determinateNixd.garbageCollector.strategy = "automatic";
  };

  user = "jonno";
  homeDir = "/Users/jonno";
  dotfilesDir = "${homeDir}/src/btp/dotfiles";
  withSecrets = "${dotfilesDir}/scripts/with-secrets";

  # Declared binary paths. `hub` is the internal @btp/hub npm CLI and `aspire`
  # has no nixpkgs package yet; both stay on mise until ticket 73 owns the npm
  # manifest / machine tool ownership. `otelcol-contrib` and `watchexec` are
  # Nix packages (no mise shims).
  hubBinary = "${homeDir}/.local/share/mise/shims/hub"; # TODO(btp/home#73)
  aspireBinary = "${homeDir}/.local/share/mise/shims/aspire"; # TODO(btp/home#73)
  miseBinary = "${homeDir}/.local/bin/mise"; # work assistant-sync still uses mise tasks
  otelcolBinary = lib.getExe' pkgs.opentelemetry-collector-contrib "otelcol-contrib";
  watchexecBinary = lib.getExe pkgs.watchexec;

  agentPath = lib.concatStringsSep ":" [
    "/etc/profiles/per-user/${user}/bin"
    "/run/current-system/sw/bin"
    "/opt/homebrew/bin"
    "${homeDir}/.local/bin"
    "${dotfilesDir}/scripts"
    "/usr/bin"
    "/bin"
    "/usr/sbin"
    "/sbin"
  ];

  cmd = lib.escapeShellArgs;
  logFile = name: "${homeDir}/Library/Logs/${name}.log";
  errLogFile = name: "${homeDir}/Library/Logs/${name}.err.log";

  otelcolAgent = {
    command = cmd [
      withSecrets
      "OTEL_CF_ACCESS_CLIENT_ID"
      "OTEL_CF_ACCESS_CLIENT_SECRET"
      "--"
      otelcolBinary
      "--config"
      "${homeDir}/.config/otelcol/config.yaml"
    ];
    serviceConfig = {
      RunAtLoad = true;
      KeepAlive = true;
      EnvironmentVariables = {
        OTEL_SDK_DISABLED = "true";
        PATH = agentPath;
      };
      WorkingDirectory = homeDir;
      StandardOutPath = logFile "otelcol";
      StandardErrorPath = errLogFile "otelcol";
    };
  };

  homeAgents = {
    otelcol = otelcolAgent;

    hub = {
      command = cmd [
        withSecrets
        "--profile"
        "life"
        "TODOIST_API_TOKEN"
        "FORGEJO_TOKEN"
        "CLOUDFLARE_HUB_TOKEN"
        "CLOUDFLARE_ACCOUNT_ID"
        "--"
        hubBinary
        "serve"
      ];
      serviceConfig = {
        RunAtLoad = true;
        KeepAlive = true;
        EnvironmentVariables = {
          HUB_HOME = "${homeDir}/src/btp/life";
          PATH = agentPath;
        };
        WorkingDirectory = "${homeDir}/src/btp/life";
        StandardOutPath = logFile "hub";
        StandardErrorPath = errLogFile "hub";
      };
    };

    life-sync-watch = {
      command = cmd [
        watchexecBinary
        "--debounce"
        "2s"
        "--ignore"
        ".git"
        "--ignore"
        "data"
        "--"
        "${homeDir}/src/btp/life/scripts/sync"
      ];
      serviceConfig = {
        RunAtLoad = true;
        KeepAlive = {
          SuccessfulExit = false;
        };
        ThrottleInterval = 60;
        Nice = 10;
        EnvironmentVariables = {
          DOTFILES = dotfilesDir;
          PATH = agentPath;
        };
        WorkingDirectory = "${homeDir}/src/btp/life";
        StandardOutPath = logFile "life-sync";
        StandardErrorPath = errLogFile "life-sync";
      };
    };

    life-sync = {
      command = cmd [ "${homeDir}/src/btp/life/scripts/sync" ];
      serviceConfig = {
        StartInterval = 600;
        Nice = 10;
        EnvironmentVariables = {
          DOTFILES = dotfilesDir;
          PATH = agentPath;
        };
        WorkingDirectory = "${homeDir}/src/btp/life";
        StandardOutPath = logFile "life-sync";
        StandardErrorPath = errLogFile "life-sync";
      };
    };
  };

  workAgents = {
    otelcol = otelcolAgent;

    aspire-dashboard = {
      command = cmd [
        aspireBinary
        "dashboard"
        "run"
        "--allow-anonymous"
        "--otlp-grpc-url"
        "http://localhost:18889"
        "--otlp-http-url"
        "http://localhost:18890"
        "--frontend-url"
        "http://localhost:18888"
        "--nologo"
        "--non-interactive"
      ];
      serviceConfig = {
        RunAtLoad = true;
        KeepAlive = true;
        EnvironmentVariables = {
          OTEL_SDK_DISABLED = "true";
          PATH = agentPath;
        };
        StandardOutPath = logFile "aspire-dashboard";
        StandardErrorPath = errLogFile "aspire-dashboard";
      };
    };

    hub = {
      command = cmd [
        withSecrets
        "--profile"
        "work"
        "GITLAB_TOKEN"
        "--"
        hubBinary
        "serve"
      ];
      serviceConfig = {
        RunAtLoad = true;
        KeepAlive = true;
        EnvironmentVariables = {
          PATH = agentPath;
        };
        WorkingDirectory = "${homeDir}/src/assistant";
        StandardOutPath = logFile "hub";
        StandardErrorPath = errLogFile "hub";
      };
    };

    # The assistant checkout's sync tasks have not been migrated yet (work
    # repo, separate from btp/home#71). Keep the old mise invocation until it
    # is.
    assistant-sync-watch = {
      command = cmd [
        miseBinary
        "watch"
        "sync"
      ];
      serviceConfig = {
        RunAtLoad = true;
        KeepAlive = {
          SuccessfulExit = false;
        };
        ThrottleInterval = 60;
        Nice = 10;
        EnvironmentVariables = {
          DOTFILES = dotfilesDir;
          PATH = agentPath;
        };
        WorkingDirectory = "${homeDir}/src/assistant";
        StandardOutPath = logFile "assistant-sync";
        StandardErrorPath = errLogFile "assistant-sync";
      };
    };

    assistant-sync = {
      command = cmd [
        miseBinary
        "run"
        "sync"
      ];
      serviceConfig = {
        StartInterval = 600;
        Nice = 10;
        EnvironmentVariables = {
          DOTFILES = dotfilesDir;
          PATH = agentPath;
        };
        WorkingDirectory = "${homeDir}/src/assistant";
        StandardOutPath = logFile "assistant-sync";
        StandardErrorPath = errLogFile "assistant-sync";
      };
    };
  };
in
{
  nixpkgs.hostPlatform = lib.mkDefault "aarch64-darwin";
  nixpkgs.config.allowUnfree = true;
  determinateNix = determinateCfg;
  system.stateVersion = 6;
  system.primaryUser = user;

  users.users.${user} = {
    name = user;
    home = homeDir;
    shell = "/bin/zsh";
  };

  # Homebrew stays for GUI/cask/App Store apps and machine-only gaps.
  homebrew = {
    enable = true;
    onActivation = {
      cleanup = "none";
      autoUpdate = false;
      upgrade = false;
    };
    global.brewfile = true;
    taps = homebrew.base.taps ++ (profileBrew.taps or [ ]);
    brews = homebrew.base.brews ++ (profileBrew.brews or [ ]);
    casks = homebrew.base.casks ++ (profileBrew.casks or [ ]);
    masApps = homebrew.base.masApps // (profileBrew.masApps or { });
  };

  system.defaults = {
    NSGlobalDomain.KeyRepeat = 2;
    NSGlobalDomain.InitialKeyRepeat = 15;
    finder.ShowPathbar = true;
    CustomUserPreferences."com.apple.Finder" = {
      AppleShowAllFiles = true;
    };
  };

  launchd.labelPrefix = "dev.jonno";
  launchd.user.agents = if profile == "work" then workAgents else homeAgents;
}
