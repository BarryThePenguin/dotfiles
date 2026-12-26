# AGENTS.md

Personal dotfiles for macOS. The machine's packages, macOS defaults,
Homebrew casks/apps, launchd agents, dotfile links and shell environment are
declared in the root Nix flake (`flake.nix`, modules in `nix/`), applied with
nix-darwin and home-manager. Files in this repo are still symlinked into
`$HOME` with out-of-store symlinks; editing a tracked file here edits the live
config.

## Layout

```
.config/          XDG config, mirrors ~/.config (mise hold-backs, git, zsh, hk, ssh, …)
.zprezto-contrib/ custom prezto modules
home/             `home` profile files: ~/AGENTS.md and ~/.config/agents
work/             `work` profile files: ~/CLAUDE.md
scripts/          executable helpers, each with a shebang
justfile          task entry points (net, retro, skills, browse, nix audits)
nix/              nix-darwin + home-manager modules, package lists, dotfile manifest
docs/agents/      per-skill config (issue tracker, triage labels, domain docs)
docs/adr/         machine-state decision records
.zshenv           sets ZDOTDIR; always sourced
```

## Machine state (Nix)

- `flake.nix` + `flake.lock` pin nixpkgs, nix-darwin, home-manager and
  Determinate Nix. `darwinConfigurations.home` and `.work` are the two macOS
  profiles; `homeConfigurations.devcontainer` is the Linux devcontainer profile
  and `devShells.<system>.default` is this repo's dev shell (also used by
  direnv via `.envrc`).
- `nix/packages.nix` owns the tools Nix qualifies for; `nix/homebrew.nix` owns
  brews/casks/MAS apps/taps; `nix/darwin.nix` owns defaults, launchd and the
  Determinate settings; `nix/home.nix` owns the shell environment and direnv.
- **One owner per tool.** Moving a tool to Nix means deleting it from
  `.config/mise/*.toml` in the same change; `just shadowing-audit` fails if
  Nix and mise shims both provide a name. Homebrew and Nix lists must not
  overlap either.
- `.config/mise/` now holds only the shrinking hold-back list, each entry
  commented with why (missing from nixpkgs, materially behind, `auto_update =
latest`, or the internal `@btp` npm packages awaiting ticket 73's global npm
  manifest). `otelcol-contrib` and `watchexec` moved to Nix; `hub` and
  `aspire` are ticket-73 launchd hold-backs.
- Apply a profile with `just darwin-switch home` (or `work`); preview with
  `just darwin-build home` (`scripts/darwin-switch [home|work] [--build]`).
  Never switch on a machine you are not applying to without reading the ADR.
  Profiles: home/work are chosen by `darwinConfigurations.<profile>`. During
  the transition `scripts/darwin-switch` with no argument reads the old
  `~/.config/mise/miserc.local.toml`.
- Clean-machine setup is `bin/bootstrap [home|work|devcontainer]`: installs
  Determinate Nix, clones this repo, runs `scripts/bootstrap-repos`, then
  applies the profile. `scripts/bootstrap-repos` clones the mutable checkouts
  (Nix cannot own them).
- Dotfile links use `config.lib.file.mkOutOfStoreSymlink` for live-edit
  semantics. `nix/dotfiles-manifest.nix` explicitly enumerates managed files
  because Nix cannot run `git ls-files` in pure evaluation; after adding or
  removing a tracked file in a managed directory, update it and run
  `just dotfiles-audit` (`scripts/dotfiles-audit`) so the drift check stays
  clean. The old `symlink-each`/`template`/`merge` modes are preserved;
  `mode = "track"` entries were mise history only and are not dotfile links.
- launchd agents live in `nix/darwin.nix` (`launchd.user.agents`) and run
  declared binaries plus `scripts/with-secrets` — no mise shims.
- `docs/adr/0001-adopt-nix-darwin.md` records the daemon-ownership decision,
  the Homebrew reconciliation, the measured nixpkgs availability table and the
  hold-back list.

## Operational commands

`just` recipes (`just --list`) are the entry points; bash logic lives in
`scripts/`: `just net-check`, `just net-fix`, `just retro-dump-session`,
`just skills-sync`, `just skills-update`, `just browse-extension`,
`just browse-pair`, `just refresh-secrets`, `just bootstrap-repos`,
`just dotfiles-audit`, `just shadowing-audit`, `just darwin-build`,
`just darwin-switch`. Run `just net-check` first when a tool fails after
laptop sleep.

## Mise config (hold-backs only)

- `.config/mise/config.toml` is the global config, linked to `~/.config/mise`.
  It now declares only the hold-back tools (plus their lock files and
  credential commands); machine packages, defaults, launchd, dotfiles and
  environment moved to Nix and were removed from mise in the same change.
- Profiles: `env` in `~/.config/mise/miserc.local.toml` (untracked, per
  machine; `home` or `work`) loads `.config/mise/mise.<profile>.toml` for the
  remaining per-profile hold-backs. The tracked `miserc.toml` defaults to
  `home`; `mise -E <profile>` overrides it for one run. CI no longer relies on
  this file for the machine gate; the repo devShell provides hk/node/prettier.
- `.config/mise/locks/` is generated; regenerate it with mise instead of
  editing. Keep each tool declared once.
- Hold-backs are listed with comments in the mise files and measured in
  `docs/adr/0001-adopt-nix-darwin.md`. Re-probe nixpkgs with the plan's
  `nixprobe` before moving one; delete it from mise and add it to
  `nix/packages.nix` together.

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

`hk check --all` is the gate; its steps live in `hk.pkl` (prettier, shellcheck,
the net-check and with-secrets hermetic tests, file-size). `just dotfiles-audit`
and `just shadowing-audit` are the machine-state drift checks; `just darwin-build
home` proves the flake evaluates and builds without switching.

## Agent skills

- Before touching issues, read `docs/agents/issue-tracker.md`.
- Before applying or creating triage labels, read `docs/agents/triage-labels.md`.
- Before exploring the domain, read `docs/agents/domain.md`.
