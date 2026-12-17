# AGENTS.md

Personal dotfiles for macOS, managed by [mise](https://mise.jdx.dev/). Files in this repo are symlinked into `$HOME`; editing a tracked file here edits the live config.

## Layout

```
.config/          XDG config, mirrors ~/.config (mise, git, zsh, opencode, ssh, …)
.zprezto-contrib/ custom prezto modules
home/             `home` profile files: ~/AGENTS.md and ~/.config/agents
work/             `work` profile files: ~/CLAUDE.md
scripts/          executable helpers, each with a shebang
docs/agents/      per-skill config (issue tracker, triage labels, domain docs)
.zshenv           sets ZDOTDIR; always sourced
```

## Mise config

- `.config/mise/config.toml` is the global config, linked to `~/.config/mise`. It declares tools, brew/mas packages and every `[dotfiles]` entry. CI reads this same file, limited to `hk`, `node` and `npm:prettier` by `MISE_ENABLE_TOOLS` in `.github/workflows/check.yml`; declare each tool once, because Renovate runs `mise lock` per config file and drops the lockfile of a duplicate declaration.
- Profiles: `env` in `~/.config/mise/miserc.local.toml` (untracked, per machine; `home`, `work` or `devcontainer`) loads `.config/mise/mise.<profile>.toml`, which selects `dotfile_groups` and adds per-profile packages, launchd agents and tools. The tracked `miserc.toml` defaults to `home`; `mise -E <profile>` overrides it for one run.
- `.config/mise/locks/` is generated; regenerate it with mise instead of editing.
- Tasks live in `.config/mise/tasks/`; `mise tasks ls` lists them. Run `net:check` first when a tool fails after laptop sleep.

## Dotfiles

Declare a new link under `[dotfiles]`, then `mise run dotfiles:install`. Preview with `mise bootstrap --dry-run`.

- Prefer `symlink-each` with `manifest = "git"` for a directory an app also writes into (`1Password`, `gh`, `mise`, `zellij`, `zsh`). A plain `symlink` makes the app write its state into this repo.
- To vary a file per profile, link each profile's variant to one fixed path from its `[dotfile_groups.<profile>.entries]` (zellij's `layouts/default.kdl` links `home.kdl` or `work.kdl`), so consumers need no profile lookup.
- `git add` a new file in a `symlink-each` directory before installing; only tracked files link.
- GitHub CLI merges shared aliases into `gh/config.yml` and tracks `gh/hosts.yml` separately.

## Verify

`hk check --all` is the gate; its steps live in `hk.pkl`.

## Agent skills

- Before touching issues, read `docs/agents/issue-tracker.md`.
- Before applying or creating triage labels, read `docs/agents/triage-labels.md`.
- Before exploring the domain, read `docs/agents/domain.md`.
