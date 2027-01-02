# AGENTS.md

Personal dotfiles for macOS. The machine's packages, macOS defaults,
Homebrew casks/apps, launchd agents, dotfile links and shell environment are
declared in the root Nix flake (`flake.nix`, modules in `nix/`), applied with
nix-darwin and home-manager. Files in this repo are still symlinked into
`$HOME` with out-of-store symlinks; editing a tracked file here edits the live
config.

## Layout

```
.config/          XDG config, mirrors ~/.config (git, zsh, hk, ssh, …)
.zprezto-contrib/ custom prezto modules
home/             `home` profile files: ~/AGENTS.md and ~/.config/agents
work/             `work` profile files: ~/CLAUDE.md
scripts/          executable helpers, each with a shebang
justfile          task entry points (net, retro, skills, browse, nix audits)
nix/              nix-darwin + home-manager modules, package lists, dotfile manifest
docs/agents/      per-skill config (issue tracker, triage labels, domain docs) and harness credential notes
docs/adr/         machine-state decision records
home/zsh/         shell fragments rendered into the Home Manager zsh config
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
- **One owner per tool.** A tool is owned by exactly one of Nix
  (`nix/packages.nix`, including the `nix/twg.nix` derivation), Homebrew
  (`nix/homebrew.nix`), the global npm manifest (`package.json` +
  `package-lock.json`), or the .NET tool manifest (`.config/dotnet-tools.json`).
  Moving a tool deletes its other declaration in the same change, and the
  `verify-machine` gate fails on any legacy tool-manager residue.
- Apply a profile with `just apply home` (or `work`): nix-darwin switch, global
  npm manifest install, work .NET tools, then `verify-machine`. Preview with
  `just darwin-build home`; apply only the CLI with `just darwin-switch home`
  (`scripts/darwin-switch [home|work] [--build]`). Never switch on a machine
  you are not applying to without reading the ADR. Profiles: home/work are
  chosen by `darwinConfigurations.<profile>`.
- Clean-machine setup is `bin/bootstrap [home|work|devcontainer]`: installs
  Determinate Nix, clones this repo, runs `scripts/bootstrap-repos`, then runs
  `scripts/apply` on macOS or the home-manager switch in the devcontainer.
  `scripts/bootstrap-repos` clones the mutable checkouts (Nix cannot own them).
- Dotfile links use `config.lib.file.mkOutOfStoreSymlink` for live-edit
  semantics. `nix/dotfiles-manifest.nix` explicitly enumerates managed files
  because Nix cannot run `git ls-files` in pure evaluation; after adding or
  removing a tracked file in a managed directory, update it and run
  `just dotfiles-audit` (`scripts/dotfiles-audit`) so the drift check stays
  clean. The old `symlink-each`/`template`/`merge` modes are preserved.
- launchd agents live in `nix/darwin.nix` (`launchd.user.agents`) and run
  declared binaries through `secretspec run --file … --scope …` — no shim
  directory.
- `docs/adr/0001-adopt-nix-darwin.md` records the daemon-ownership decision,
  the Homebrew reconciliation and the measured nixpkgs availability table;
  `docs/adr/0002-machine-tool-ownership.md` records the final tool ownership.

## Tool manifests

- `package.json` + `package-lock.json` pin the global npm CLIs, including the
  internal `@btp/*` packages. `scripts/install-npm-tools` installs them with the
  Nix npm into `~/.local/share/npm-global` (bins in
  `~/.local/share/npm-global/node_modules/.bin`). Normal npm/pnpm use reads the
  generated `~/.npmrc`; the bootstrap install script still obtains
  `FORGEJO_NPM_TOKEN` through `secretspec run --file secretspec.toml --scope
npm` in a private npmrc and never writes it to a tracked file or output, so a
  fresh machine can install before `just refresh-secrets` runs. Renovate
  updates the manifest through the shared `local>btp/renovate-config` preset.
- `.config/dotnet-tools.json` pins the .NET tools (`dotnet-ef`, `aspire`);
  `scripts/install-dotnet-tools` installs them into
  `~/.local/share/dotnet-tools`. Renovate updates the bare versions, and the
  work profile exports `DOTNET_ROOT` for the shims.
- `nix/homebrew.nix` owns brews, casks, Mac App Store apps and taps; new
  machine-only gaps go there where a formula or cask exists. `nix/twg.nix` is
  the only self-owned derivation, for the vendor binary with no package
  channel.
- `just verify-machine` checks that no legacy tool-manager configuration,
  binary, shim directory, active shell/script reference or launchd reference
  remains in this checkout, the machine home or the planning `home` checkout,
  that the declared Nix, Homebrew and npm state resolves, and that generated
  native credential files (`~/.npmrc`,
  `~/.config/issue-tools/credentials.json`, `~/.config/ci/woodpecker-token`,
  `~/.config/doist/todoist-token` and `~/.pi/agent/auth.json`) exist with
  mode 0600 without comparing their values.

## Operational commands

`just` recipes (`just --list`) are the entry points; bash logic lives in
`scripts/`: `just net-check`, `just net-fix`, `just retro-dump-session`,
`just skills-sync`, `just skills-update`, `just browse-extension`,
`just browse-pair`, `just refresh-secrets`, `just bootstrap-repos`,
`just install-npm-tools`, `just install-dotnet-tools`, `just verify-machine`,
`just dotfiles-audit`, `just darwin-build`, `just darwin-switch`, `just apply`.
Run
`just net-check` first when a tool fails after laptop sleep.

## Secrets

1Password is the single source of truth. `secretspec.toml` is the estate-wide
declaration of secret names, 1Password item/field references, scope membership
and provider chains; `secretspec` resolves live values through `op` and falls
back to the committed SOPS/age caches. The age key stays in the login keychain
(`SOPS_AGE_KEY_CMD` in `home/zsh/env.zsh` and in the manifest's cache provider
URIs; the keychain service name is a historical convention). Interactive shells
export `SECRETSPEC_FILE` pointing at this repo's `secretspec.toml`.

### Credential model

Agents run ordinary tools and each consumer resolves its own credential.
Estate-owned tools use one contract: a non-empty explicit environment override
(for CI, hosted callers and tests — never the laptop agent default), then the
generated native file, then a clear error naming `refresh-secrets`.
Third-party tools keep their native mechanisms (`gh` keychain, git credential
helper, kube exec plugin, npm user config, harness OAuth/keychain). No secret
values belong in agent shells, harness environments or lifecycle scripts. This
is least-privilege by default, not an OS boundary or containment: same-UID
agents can reach anything the human can if they look, and harness permission
rules or keychain prompts are accident reduction.

- The `secretspec` agent skill teaches the SecretSpec workflow. When a command
  needs a declared secret, an agent may run
  `secretspec run --file ~/src/btp/dotfiles/secretspec.toml --scope <scope>
--reason "<why>" -- <command>` so only that scope's secrets reach the child.
  Prefer the existing native files for ordinary commands; never print values.
- `scripts/refresh-secrets` is the only writer of generated native files. Run
  it explicitly with `just refresh-secrets` on a new machine and after
  rotation: update the 1Password item, then rerun. It resolves forced live
  values with `secretspec get --file secretspec.toml --provider onepassword`
  and materialises:
  - `~/.npmrc` with the literal read-only `FORGEJO_NPM_TOKEN` (no environment
    interpolation and no publish credential);
  - `${XDG_CONFIG_HOME:-$HOME/.config}/ci/woodpecker-token` for the read-only
    CI reader identity from `WOODPECKER_CI_READER_TOKEN`;
  - `~/.config/issue-tools/credentials.json` keyed by forge host, mapping
    `code.jonno.dev` to `FORGEJO_TOKEN`;
  - `~/.config/doist/todoist-token` from `TODOIST_API_TOKEN`;
  - `~/.pi/agent/auth.json`, merging `opencode-go` and `opencode` API-key
    entries from `OPENCODE_API_KEY` while preserving unrelated/OAuth entries
    (malformed existing JSON fails without changing the file).
- Generated native files are written atomically only when every secret they
  need resolves; outputs stay 0600, live outside git and the Nix store, and
  names only are printed. Failure leaves the prior file unchanged and exits
  non-zero. `scripts/refresh-secrets` also refreshes the committed ciphertext
  caches `secrets/dotfiles.env.sops`, the sibling life checkout's
  `secrets/life.env.sops` (`LIFE_REPO` overrides the sibling path) and
  `~/.wakatime.cfg` from `secrets/wakatime.cfg.sops`
  whose API key source is `op://Private/wakapi.jonno.dev API Key/credential`.
- `just verify-machine` checks that `~/.npmrc`,
  `~/.config/issue-tools/credentials.json`, `~/.config/ci/woodpecker-token`,
  `~/.config/doist/todoist-token` and `~/.pi/agent/auth.json` exist with mode
  0600 without reading or comparing their values.
- Harness credential matrix and evidence:
  `docs/agents/harness-credentials.md`. Only pi takes a 1Password-originated
  credential in a file-backed store; OpenCode (V2 database/OAuth), Claude Code
  (OAuth/keychain) and Codex (harness login) are harness-managed and get no
  generated credential file.
- MCP configs are not generated. Local stdio servers resolve their own
  credentials (`doist-mcp` reads the generated doist token file, no secret is
  stored in the repo or Nix configuration) and remote servers use harness OAuth
  or an existing placeholder reference.
- Caches are committed ciphertext (`.sops.yaml` sets the age recipient); never
  commit plaintext or gitignore the caches.
- Known refresh gap (verify before relying on it): if 1Password has no item for
  `CLOUDFLARE_HUB_TOKEN`, create `Cloudflare Hub Token` (field `token`) in the
  Homelab vault so `refresh-secrets` can refresh the life cache; until then it
  leaves the life cache unchanged and exits non-zero naming the missing secret.

### SecretSpec and SOPS

`secretspec.toml` and the committed SOPS/age caches back launchd, MCP, agent
scopes and native-file refresh. Probe access with
`secretspec check --file secretspec.toml --scope <scope> --explain --reason …`
without printing values; `secretspec audit` shows this machine's access log.
The 1Password provider uses the existing `op` desktop integration.

`scripts/refresh-secrets.test.sh` (stubbed `secretspec`/`sops`) is the hermetic
black-box test run by `hk check --all`; `hk.pkl`'s shellcheck step lists the
extensionless scripts explicitly. Homelab, life and review declare their own
scopes/manifests or resolve their own credentials; the previous `with-secrets`
wrapper and `op-map` are gone.

The accepted losses from the previous secret broker remain: no generic lease
listing, secret scan command or MCP `request_secret` tool.

## Verify

`hk check --all` is the gate; its steps live in `hk.pkl` (prettier, shellcheck,
file-size, Nix format/eval, and the script hermetic tests).
`just verify-machine` is the machine bootstrap verification command;
`just dotfiles-audit` is the manifest drift check, and `just darwin-build home`
proves the flake evaluates and builds without switching.

## Agent skills

- Before touching issues, read `docs/agents/issue-tracker.md`.
- Before applying or creating triage labels, read `docs/agents/triage-labels.md`.
- Before exploring the domain, read `docs/agents/domain.md`.
