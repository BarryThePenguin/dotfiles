# nix-darwin system state shared by the home and work profiles.
{
  config,
  lib,
  pkgs,
  profile,
  ...
}:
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
      # Determinate Nix 3.23+ emits OTLP traces. The local launchd collector
      # forwards them to the homelab gateway; CLI invocations already inherit
      # OTEL_EXPORTER_OTLP_ENDPOINT from nix/home.nix, but the daemon does not
      # inherit shell environment and needs its own configuration.
      otlp = true;
      otlp-endpoint = "http://127.0.0.1:4318";
    };
    determinateNixd.garbageCollector.strategy = "automatic";
  };

  user = "jonno";
  homeDir = "/Users/jonno";
  dotfilesDir = "${homeDir}/src/btp/dotfiles";
  secretSpecFile = "${dotfilesDir}/secretspec.toml";
  secretSpec = lib.getExe pkgs.secretspec;

  # Declared binary paths. `hub` comes from the global npm manifest in
  # package.json and `aspire` from the .NET tool manifest in
  # .config/dotnet-tools.json; both install into deterministic directories so
  # launchd never resolves through a shim directory. `otelcol-contrib` and
  # `watchexec` are Nix packages.
  npmGlobalBin = "${homeDir}/.local/share/npm-global/node_modules/.bin";
  dotnetToolsBin = "${homeDir}/.local/share/dotnet-tools";
  hubBinary = "${npmGlobalBin}/hub";
  aspireBinary = "${dotnetToolsBin}/aspire";
  otelcolBinary = lib.getExe' pkgs.opentelemetry-collector-contrib "otelcol-contrib";
  watchexecBinary = lib.getExe pkgs.watchexec;

  agentPath = lib.concatStringsSep ":" [
    "/etc/profiles/per-user/${user}/bin"
    "/run/current-system/sw/bin"
    "/opt/homebrew/bin"
    "${homeDir}/.local/bin"
    npmGlobalBin
    dotnetToolsBin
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
      secretSpec
      "run"
      "--file"
      secretSpecFile
      "--scope"
      "otelcol"
      "--reason"
      "Run the local OpenTelemetry collector"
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
        secretSpec
        "run"
        "--file"
        secretSpecFile
        "--scope"
        "hub-life"
        "--reason"
        "Run the home hub launchd agent"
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
        secretSpec
        "run"
        "--file"
        secretSpecFile
        "--scope"
        "hub-work"
        "--reason"
        "Run the work hub launchd agent"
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
