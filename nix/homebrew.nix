# Declarative Homebrew packages. This is the single source of truth: the old
# tracked .config/homebrew/Brewfile (cyberduck, gpg-suite-no-mail, keybase and
# the showpad tap/formulae) was folded in here and removed. See the ADR for
# what was kept and dropped.
{ }:
{
  base = {
    brews = [
      "coreutils"
      "git"
      "jj"
      "mas"
      "dekit"
      "podman"
      "terminal-notifier"
      "watchman"
      "workmux"
      "xorriso"
      "yazi"
      "zsh"
    ];

    casks = [
      "1password"
      "1password-cli"
      "atuin-desktop"
      "bruno"
      "cyberduck"
      "dbeaver-community"
      "firefox@developer-edition"
      "flux-app"
      "font-fira-code-nerd-font"
      "ghostty"
      "github"
      "gpg-suite-no-mail"
      "keybase"
      "macpass"
      "podman-desktop"
      "todoist-app"
      "visual-studio-code"
    ];

    masApps = {
      Boop = 1518425043;
      CrystalFetch = 6454431289;
      DaisyDisk = 411643860;
      HazeOver = 430798174;
      Magnet = 441258766;
      "The Unarchiver" = 425424353;
      Xcode = 497799835;
      Mindwtr = 6758597144;
      Wireguard = 1451685025;
    };

    taps = [ ];
  };

  home = {
    taps = [
      {
        name = "controlplaneio-fluxcd/tap";
        trusted = true;
      }
    ];

    brews = [
      "controlplaneio-fluxcd/tap/flux-operator"
    ];

    casks = [
      "headlamp"
      "moonlight"
      "notion"
      "opencode-desktop"
      "utm"
      "zed"
    ];
  };

  work = {
    taps = [
      {
        name = "showpad/gitlab";
        clone_target = "git@gitlab.com:showpad-code/devops/homebrew.git";
        trusted = true;
      }
    ];

    brews = [
      "awscli"
      "bash"
      "fzf"
      {
        name = "showpad/gitlab/assume-it";
        trusted = true;
      }
      {
        name = "showpad/gitlab/connect-it";
        trusted = true;
      }
    ];

    casks = [
      "coderabbit"
      "session-manager-plugin"
    ];

    masApps = {
      "Okta Verify" = 490179405;
    };
  };
}
