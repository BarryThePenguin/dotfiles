# The dotfiles surface managed by nix-darwin/home-manager, enumerated
# explicitly because Nix cannot run git ls-files in pure evaluation.
# scripts/dotfiles-audit diffs this against git ls-files so a new tracked file
# in a managed directory fails loudly instead of going unlinked.
{
  # Directories copied link-by-link (symlink-each): source dir -> tracked files.
  symlinkEach = {
    ".config/1Password" = [
      ".config/1Password/ssh/agent.toml"
    ];
    ".config/hk" = [
      ".config/hk/config.pkl"
    ];
    ".config/zellij" = [
      ".config/zellij/config.kdl"
      ".config/zellij/layouts/home.kdl"
      ".config/zellij/layouts/work.kdl"
    ];
    ".zprezto-contrib" = [
      ".zprezto-contrib/atuin/init.zsh"
      ".zprezto-contrib/brew/init.zsh"
      ".zprezto-contrib/flux/init.zsh"
      ".zprezto-contrib/gh/init.zsh"
      ".zprezto-contrib/hk/init.zsh"
      ".zprezto-contrib/jj/init.zsh"
      ".zprezto-contrib/kubectl/init.zsh"
      ".zprezto-contrib/npm/init.zsh"
      ".zprezto-contrib/op/init.zsh"
      ".zprezto-contrib/podman/init.zsh"
      ".zprezto-contrib/starship/init.zsh"
      ".zprezto-contrib/workmux/init.zsh"
    ];
    "home/agents" = [
      "home/agents/artifact-families.md"
      "home/agents/ci.md"
      "home/agents/connectivity.md"
      "home/agents/research.md"
      "home/agents/retro.md"
    ];
  };

  # Tracked files under any of these directories must all be declared in this
  # file.
  managedDirs = [
    ".config/1Password"
    ".config/hk"
    ".config/zellij"
    ".zprezto-contrib"
    "home/agents"
    "work"
  ];

  # Single files linked to the same-named path under $HOME: source -> target.
  repoLinks = {
    ".config/atuin/config.toml" = ".config/atuin/config.toml";
    ".config/ghostty/config" = ".config/ghostty/config";
    ".config/git/btp.gitconfig" = ".config/git/btp.gitconfig";
    ".config/git/ignore" = ".config/git/ignore";
    ".config/git/work.gitconfig" = ".config/git/work.gitconfig";
    ".config/gpg/gpg-agent.conf" = ".config/gpg/gpg-agent.conf";
    ".config/gpg/gpg.conf" = ".config/gpg/gpg.conf";
    ".config/nogon/config.yml" = ".config/nogon/config.yml";
    ".config/jj/config.toml" = ".config/jj/config.toml";
    ".config/review/config.toml" = ".config/review/config.toml";
    ".config/starship/starship.toml" = ".config/starship/starship.toml";
    ".config/workmux/config.yaml" = ".config/workmux/config.yaml";
    ".pi/agent/mcp.json" = ".pi/agent/mcp.json";
    ".config/ssh/config" = ".ssh/config";
    "home/AGENTS.md" = "AGENTS.md";
  };

  # Whole repository directories symlinked to a different target.
  repoDirs = {
    "home/agents" = ".config/agents";
  };

  # Rendered templates: source -> target.
  templates = {
    ".config/git/config" = ".config/git/config";
  };

  # Files merged into an app-owned target rather than replaced: source -> target.
  merges = {
    json = {
      ".claude/statusline.json" = ".claude/settings.json";
    };
    yaml = {
      ".config/gh/config.yml" = ".config/gh/config.yml";
    };
    toml = {
    };
  };

  # Profile-specific whole-file links: source -> target.
  profileLinks = {
    "home" = {
      ".config/zellij/layouts/home.kdl" = ".config/zellij/layouts/default.kdl";
      ".config/otelcol/home.yaml" = ".config/otelcol/config.yaml";
      ".config/opencode/cli.json" = ".config/opencode/cli.json";
      ".config/opencode/opencode.jsonc" = ".config/opencode/opencode.jsonc";
      ".config/opencode/tui.json" = ".config/opencode/tui.json";
      "CLAUDE.md" = "CLAUDE.md";
    };
    "work" = {
      ".config/zellij/layouts/work.kdl" = ".config/zellij/layouts/default.kdl";
      ".config/otelcol/work.yaml" = ".config/otelcol/config.yaml";
      "work/CLAUDE.md" = "CLAUDE.md";
    };
  };

  # Profile-specific merges: format -> source -> target.
  profileMerges = {
    "home" = {
      json = {
      };
      yaml = {
      };
      toml = {
      };
    };
    "work" = {
      json = {
        ".mcp.json" = ".mcp.json";
      };
      yaml = {
      };
      toml = {
        ".config/codex/defaults.toml" = ".codex/config.toml";
      };
    };
  };

  # skills/skills files linked link-by-link (relative to the skills/ directory).
  skills = [
    "comment-audit/SKILL.md"
    "comment-trim/SKILL.md"
    "comment-trim/scripts/comments-only.py"
    "jev/SKILL.md"
    "model-routing/REFERENCE.md"
    "model-routing/SKILL.md"
    "show-me/SKILL.md"
    "todoist-check-in/SKILL.md"
    "todoist-process-inbox/SKILL.md"
    "todoist-triage/SKILL.md"
  ];

  # Directories under $HOME that receive the skills links, per profile.
  skillsTargets = {
    base = [
      ".agents/skills"
      ".pi/agent/skills"
    ];
    home = [
      ".config/opencode/skills"
    ];
    work = [
      ".claude/skills"
    ];
  };

  # Whole external directories symlinked under $HOME: target -> path from $HOME.
  externalDirs = {
    ".pi/agent/agents" = "src/btp/agent-tools/subagent-pi/agents";
    ".pi/agent/extensions/issue-tools-pi" = "src/btp/issue-tools/issue-tools-pi";
    ".pi/agent/extensions/subagent-pi" = "src/btp/agent-tools/subagent-pi";
    ".pi/agent/prompts" = "src/btp/agent-tools/subagent-pi/prompts";
  };
}
