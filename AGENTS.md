# AGENTS.md

Personal dotfiles for macOS, managed by [mise](https://mise.jdx.dev/). Files in this repo are symlinked into `$HOME`; editing a tracked file here edits the live config.

## Layout

```
.config/          XDG config, mirrors ~/.config (mise, git, zsh, opencode, ssh, …)
.zprezto-contrib/ custom prezto modules
home/             `home` profile files: ~/AGENTS.md and ~/.config/agents
work/             `work` profile files: ~/CLAUDE.md
scripts/          executable helpers, each with a shebang
justfile          task entry points (net, retro, skills, browse)
docs/agents/      per-skill config (issue tracker, triage labels, domain docs)
.zshenv           sets ZDOTDIR; always sourced
```

## Mise config

- `.config/mise/config.toml` is the global config, linked to `~/.config/mise`. It declares tools, brew/mas packages and every `[dotfiles]` entry. CI reads this same file, limited to `hk`, `node` and `npm:prettier` by `MISE_ENABLE_TOOLS` in `.github/workflows/check.yml`; declare each tool once, because Renovate runs `mise lock` per config file and drops the lockfile of a duplicate declaration.
- Profiles: `env` in `~/.config/mise/miserc.local.toml` (untracked, per machine; `home`, `work` or `devcontainer`) loads `.config/mise/mise.<profile>.toml`, which selects `dotfile_groups` and adds per-profile packages, launchd agents and tools. The tracked `miserc.toml` defaults to `home`; `mise -E <profile>` overrides it for one run.
- `.config/mise/locks/` is generated; regenerate it with mise instead of editing.
- Operational commands are `just` recipes (`just --list`) whose bash logic lives in `scripts/`: `just net-check`, `just net-fix`, `just retro-dump-session`, `just skills-sync`, `just skills-update`, `just browse-extension`, `just browse-pair`. Run `just net-check` first when a tool fails after laptop sleep.

## Dotfiles

Declare a new link under `[dotfiles]`, then apply with `mise bootstrap --only dotfiles,repos,tools --yes` (until the Nix migration owns dotfile links). Preview with `mise bootstrap --dry-run`.

- Prefer `symlink-each` with `manifest = "git"` for a directory an app also writes into (`1Password`, `gh`, `mise`, `zellij`, `zsh`). A plain `symlink` makes the app write its state into this repo.
- To vary a file per profile, link each profile's variant to one fixed path from its `[dotfile_groups.<profile>.entries]` (zellij's `layouts/default.kdl` links `home.kdl` or `work.kdl`), so consumers need no profile lookup.
- `git add` a new file in a `symlink-each` directory before installing; only tracked files link.
- GitHub CLI merges shared aliases into `gh/config.yml` and tracks `gh/hosts.yml` separately.

## Secrets

1Password is the single source of truth. `op` resolves live values and the age
key stays in the login keychain (`SOPS_AGE_KEY_CMD` in `.zshenv`; the keychain
service name is a historical convention). `scripts/op-map` lists each secret
name and its 1Password item/field reference.

- `scripts/with-secrets [--profile dotfiles|life|work] [--cache FILE]... [--live|--cached] [--as-file [VAR=]NAME]... SECRET... -- CMD`
  runs a command with only the named secrets in its environment. It reads
  live with `op read` and falls back to the committed cache when 1Password is
  locked or offline; `--as-file` materialises a private `600` temp file under
  `$TMPDIR` and cleans it up on exit. Any secret that resolves from neither
  source fails loudly and the command never runs.
- `scripts/refresh-secrets` materialises the caches from 1Password via `op`
  and prints only names: `secrets/dotfiles.env.sops` (`--profile dotfiles`),
  the sibling life checkout's `secrets/life.env.sops` (`--profile life`), and
  `~/.wakatime.cfg` from `secrets/wakatime.cfg.sops`. Set `LIFE_REPO` to
  override the sibling life checkout. A cache is written atomically only when
  every one of its secrets resolves; otherwise it is left unchanged and the
  command exits non-zero. `secrets/wakatime.cfg.sops` is a whole-file SOPS
  cache whose API key source is `op://Private/wakapi.jonno.dev API Key/credential`.
- Caches are committed ciphertext (`.sops.yaml` sets the age recipient); never
  commit plaintext or gitignore the caches.
- Known refresh gap: 1Password has no item for `CLOUDFLARE_HUB_TOKEN` yet (its
  life cache value was seeded from the previous age cache). Create
  `Cloudflare Hub Token` (field `token`) in the Homelab vault so
  `refresh-secrets` can refresh the life cache; until then it leaves the life
  cache unchanged and exits non-zero naming the missing secret.
- `scripts/with-secrets.test.sh` is the hermetic black-box test run by
  `hk check --all` (`with_secrets_test`); `hk.pkl`'s shellcheck step lists the
  extensionless scripts explicitly.
- Accepted losses from the previous secret broker: its audit log, generic
  lease listing, secret scan command and MCP `request_secret` tool.

## Verify

`hk check --all` is the gate; its steps live in `hk.pkl` (prettier, shellcheck, the net-check and with-secrets hermetic tests, file-size).

## Agent skills

- Before touching issues, read `docs/agents/issue-tracker.md`.
- Before applying or creating triage labels, read `docs/agents/triage-labels.md`.
- Before exploring the domain, read `docs/agents/domain.md`.
