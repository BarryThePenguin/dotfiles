# 0001 — Adopt nix-darwin and home-manager for the dotfiles machine state

Status: Accepted. Implemented in btp/home#72 (part of btp/home#65).

Prior art: the user's untracked `docs/nix-migration.md` (phases 0–5, measured
availability, one-owner invariant). That document says "fnox stays"; spec 65
and ticket 66 supersede it: fnox is gone, replaced by `scripts/with-secrets`,
committed SOPS/age caches and the 1Password `op` CLI. Everything else follows
its plan.

## Context

This repository was the machine's package manager, dotfile deployer, macOS
defaults writer, launchd declarer and shell environment, all through mise's
`config.toml`, `mise.home.toml`, `mise.work.toml` and an imperative
`~/.config/homebrew/Brewfile`. Spec 65 removes mise and fnox in favour of Nix
as the machine toolchain authority.

## Decision

Use one flake (`flake.nix` + `flake.lock`) with:

- **nix-darwin** for system state: macOS defaults, declarative Homebrew
  brews/casks/Mac App Store apps/taps, the login shell, GC/Nix settings and
  launchd user agents.
- **home-manager** for user state: Nix packages, shell environment, direnv and
  the dotfile links.
- **Pinned inputs**, not the per-machine registry: nixpkgs rev
  `c6886d43ba48ee635b6fdd0959ce725b4d72efd2` (27.05.20261224), nix-darwin rev
  `01dde221faa09bec1d8a34520c7dfba645eacb13`, home-manager rev
  `b6cc56a63aff4bbf35f9b147820d3ff55a4acdce`, Determinate rev
  `0708f5aebb7de7751ac1b4af184a103d086bf3d0`. Renovate updates `flake.lock`.
- **Profiles**: `darwinConfigurations.home`, `darwinConfigurations.work`, and
  `homeConfigurations.devcontainer` (Linux, home-manager standalone) plus a
  `devShells.<system>.default` for the repository. `scripts/darwin-switch`
  chooses home or work; during the transition it reads the old
  `~/.config/mise/miserc.local.toml` when no argument is given.

The flake sits at the repository root rather than `nix/flake.nix` (a small
deviation from the plan): it is the conventional place for `flake.lock`,
`nix flake` discovery, `direnv`'s `use flake`, Renovate's Nix manager and the
future repository devShell. Nix modules live in `nix/`.

### Daemon ownership (decision A)

**Decision: keep Determinate Nix as the daemon owner; use Determinate's
nix-darwin module with `determinateNix.enable = true` (which forces
`nix.enable = false`).**

Evidence inspected on the machine (2026-12-26):

- `nix --version` → `nix (Determinate Nix 3.24.2) 2.35.3`; `/nix/receipt.json`
  records version `3.24.2`.
- `/usr/local/bin/determinate-nixd daemon` runs as root; launchd lists
  `systems.determinate.nix-daemon` and `systems.determinate.nix-store`;
  `/nix/var/determinate/determinate-nixd.socket` points at
  `/var/run/determinate-nixd.socket`.
- `/etc/nix/nix.conf` starts `# DETERMINATE NIX CONFIG / do not modify!` and
  `/etc/nix/nix.custom.conf` exists.
- There is no `darwin-rebuild` and no `/run/current-system`: nix-darwin has
  never owned Nix here.

Letting nix-darwin manage `nix.*` would fight the installer over
`/etc/nix/nix.conf` and the launchd daemons. Determinate's module sets
`nix.enable = false`, so nix-darwin leaves the daemon alone, while still
letting us declare Nix settings and Determinate Nixd settings:

- `nix.settings.auto-optimise-store` is expressed as
  `determinateNix.customSettings.auto-optimise-store = true`.
- The plan's §7.7 `nix.gc.automatic` (weekly, keep ~30 days) is expressed as
  `determinateNix.determinateNixd.garbageCollector.strategy = "automatic"`,
  Determinate's native background collector. The module exposes no retention
  window; this is an accepted small deviation. The automatic GC is what
  Determinate supports for its own daemon.

### Homebrew stays, declaratively

Homebrew remains the channel for GUI casks, Mac App Store apps and machine-only
gaps (dekit has no nixpkgs package). `homebrew.{brews,casks,masApps,taps}` in
`nix/homebrew.nix` is now the single source of truth. The tracked
`.config/homebrew/Brewfile` and its `~/.config/homebrew/Brewfile` dotfile link
were deleted so two lists cannot drift again. `homebrew.global.brewfile = true`
makes manual `brew bundle` use nix-darwin's generated Brewfile.

Reconciliation of all four old sources (base `[bootstrap.packages]`, home
profile, work profile, and the divergent tracked Brewfile):

- **Kept, folded in from the Brewfile**: casks `cyberduck`,
  `gpg-suite-no-mail`, `keybase` (they were commented out in `config.toml` but
  active in the Brewfile and installed); work tap `showpad/gitlab` with its
  trusted clone target and the `showpad/gitlab/assume-it` and
  `showpad/gitlab/connect-it` formulae.
- **Kept**: the union of all previously active base/home/work brews, casks,
  MAS ids and the work cask `session-manager-plugin`.
- **Dropped**: the duplicate tracked Brewfile itself (and its symlink).
- **`awscli`**: already declared as a Homebrew brew in the work profile and
  installed at 2.44.8; Homebrew keeps ownership and the mise `aws-cli` tool pin
  (2.44.5) is removed.
- **`copilot`**: the mise pin matched nixpkgs `github-copilot-cli` 1.0.129
  exactly and evaluates now (the old `copilot-cli` attribute is removed for
  EOL). Nix owns it. A pre-existing, undeclared `copilot-cli` Homebrew cask is
  also installed on this machine; it was not in any old declared list or
  Brewfile, so it is not declared here and can be removed with
  `brew uninstall --cask copilot-cli` after the switch.
- **Left unmanaged**: pre-existing undeclared Homebrew state (`cloudflared`,
  `just`, `mprocs`, `stow`, `git-filter-repo`, `copilot-cli`, taps
  `chmouel/lazyworktree` and `mongodb/brew`). `homebrew.onActivation.cleanup`
  stays `none` so switching does not delete them; review them separately.

### Live-edit dotfiles: out-of-store symlinks and an explicit manifest

`home.file` normally copies into `/nix/store` read-only, which would break
"editing a tracked file here edits the live config" and would clobber
app-written paths. Every managed link uses
`config.lib.file.mkOutOfStoreSymlink` pointing at the mutable checkout
(`$HOME/src/btp/dotfiles` or the sibling repos), preserving `symlink` and
`symlink-each` semantics. `force = true` lets home-manager replace the
existing mise-created symlinks on the first switch.

The `manifest = "git"` magic cannot be reproduced in pure Nix evaluation, so
`nix/dotfiles-manifest.nix` enumerates the tracked files under every
`symlink-each` directory, explicit links, templates, merges, profile links and
the external skills files. `scripts/dotfiles-audit` (`just dotfiles-audit`)
diffs that manifest against `git ls-files` for the repository and the skills
checkout, so a new tracked file in a managed directory fails loudly instead of
going unlinked.

Two non-link modes are preserved explicitly:

- `template`: `.config/git/config` is rendered with `{{ env.HOME }}` replaced
  by the home directory (store copy, as before; not a live symlink).
- `merge`: `.claude/statusline.json` into `~/.claude/settings.json` and
  `.config/gh/config.yml` into `~/.config/gh/config.yml` (base), plus work's
  `.mcp.json` and `.config/codex/defaults.toml` into `~/.codex/config.toml`.
  A small activation script merges these idempotently with `jq`, `yq` and
  `remarshal` so app-owned files keep their other keys.

The mise `mode = "track"` history entries (`.claude/agents`,
`.claude/settings.json`, `.claude/statusline-command.sh`,
`.config/gh/hosts.yml`, `.npmrc`) were history only, never deployment links,
and are not dotfile links.

### One owner per tool

`nix/packages.nix`, `nix/homebrew.nix` and `.config/mise/*.toml` are disjoint.
Every tool moved to `home.packages` is removed from mise's `[tools]` in this
change. `scripts/shadowing-audit` (`just shadowing-audit`) fails if an
executable name appears in both the Nix profile and the mise shim directory.
The mise profile mechanism and lockfiles remain only for the hold-backs below.

Measured against the pinned nixpkgs (`c6886d43…`, 27.05.20261224) with the
plan's `nixprobe`.

#### Moved to Nix (not materially behind)

| Tool (mise pin)                                                                                                                                            | nixpkgs                    | Decision                                                               |
| ---------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------- | ---------------------------------------------------------------------- |
| hk 2.18.0                                                                                                                                                  | 2.18.0                     | moved (drift closed since the plan)                                    |
| usage 7.6.1                                                                                                                                                | 7.6.0                      | moved (patch behind only)                                              |
| nogon (hister) 0.22.0                                                                                                                                      | nogon 0.22.0               | moved                                                                  |
| databricks-cli 1.32.0                                                                                                                                      | 1.32.0                     | moved                                                                  |
| copilot 1.0.129                                                                                                                                            | github-copilot-cli 1.0.129 | moved (`copilot-cli` attr EOL; `github-copilot-cli` works)             |
| opentelemetry-collector-contrib 0.167.0                                                                                                                    | 0.166.0                    | moved (one minor behind; removes launchd shim)                         |
| watchexec 2.9.1                                                                                                                                            | 2.5.1                      | moved (flags used by life-sync-watch are stable; removes launchd shim) |
| cloudflared 2026.12.2                                                                                                                                      | 2026.11.1                  | moved (one month behind)                                               |
| kubectl 1.38.0                                                                                                                                             | 1.37.4                     | moved (one minor behind)                                               |
| typescript 7.1.2                                                                                                                                           | 7.0.2                      | moved (one minor behind)                                               |
| prettier 3.10.3                                                                                                                                            | 3.10.1                     | moved (patch behind)                                                   |
| shellcheck 0.12.0                                                                                                                                          | 0.11.0                     | moved (one minor behind)                                               |
| yq 4.55.1                                                                                                                                                  | 4.54.1                     | moved (one minor behind)                                               |
| ast-grep 0.51.4                                                                                                                                            | 0.51.3                     | moved (patch behind)                                                   |
| atuin 18.29.0                                                                                                                                              | 18.28.0                    | moved (one minor behind)                                               |
| deno 2.9.9                                                                                                                                                 | 2.9.8                      | moved (patch behind)                                                   |
| lima 2.3.1                                                                                                                                                 | 2.3.0                      | moved (patch behind)                                                   |
| ilspycmd 11.3.0.10298                                                                                                                                      | 11.2                       | moved (one minor behind)                                               |
| datadog pup 3.2.7                                                                                                                                          | datadog-pup 3.2.8          | moved (newer)                                                          |
| forgejo-cli, woodpecker-cli, age, flux2, gh, go, golangci-lint, jq, kopia, mkcert, node, python, ripgrep, rust, sops, starship, uv, zellij, cargo-binstall | equal or newer             | moved                                                                  |
| java 27.0.1                                                                                                                                                | temurin-bin-27 27.0.0      | moved (same distribution, patch behind)                                |
| helm 4.3.3, kind 0.33.0, cosign 3.1.7, slsa-verifier 2.7.1                                                                                                 | equal                      | moved                                                                  |
| csharp-ls 0.30.0, dotnet 11.0.100, git-lfs 3.8.1, glab 1.140.0                                                                                             | equal or newer             | moved                                                                  |

#### Held back in mise or Homebrew

| Tool (mise pin)                                                                                                          | nixpkgs           | Decision                                                                                                       |
| ------------------------------------------------------------------------------------------------------------------------ | ----------------- | -------------------------------------------------------------------------------------------------------------- |
| aube 2.12.1                                                                                                              | 1.32.0            | **hold in mise** — major version behind                                                                        |
| podman 6.2.1                                                                                                             | 6.2.1             | **hold in mise** — version matches, but the Darwin build fails in gfxstream-0.1.2 (libkrun/krunkit dependency) |
| dotnet-ef 11.0.1                                                                                                         | 10.0.9            | **hold in mise** — major version behind                                                                        |
| opencode 2.6.7                                                                                                           | 2.6.7             | **hold in mise** — `auto_update = latest`; nixpkgs happens to match today but pins a snapshot                  |
| claude-code, codex                                                                                                       | 2.1.357 / 0.180.0 | **hold in mise** — `auto_update = latest`                                                                      |
| npm:@typespec/compiler 1.19.0                                                                                            | typespec 1.4.0    | **hold in mise** — far behind; ticket 73 npm manifest                                                          |
| npm:@btp/* (including hub)                                                                                               | absent            | **hold in mise** — internal Forgejo npm packages; ticket 73 global npm manifest owns them                      |
| mr-boxington, pi, workmux, aspire, twg, viteplus, coderabbit, auggie, flux-operator, signoz-mcp-server, @opencode/browse | absent            | **hold in mise** — no nixpkgs attribute                                                                        |
| aws-cli 2.44.5                                                                                                           | awscli2 2.39.4    | Homebrew `awscli` owns it (2.44.8, already declared/installed); removed from mise                              |

`signoz-mcp-server` was listed as missing in the spec notes at 2026-12-10 and
is still absent; `hk`, `nogon`, `databricks-cli`, `usage`, `copilot`,
`otelcol-contrib` and `watchexec` were re-probed and moved where present and
not materially behind. `podman`'s version matches the mise pin, but
`darwin-rebuild build` proved nixpkgs' Darwin podman unbuildable here
(`gfxstream-0.1.2` fails to compile under libkrun/krunkit), so it is held back
in mise with that justification. `dekit` is absent from nixpkgs and stays a Homebrew
brew. `knip` (used via `npx @knip/mcp`) and `virtctl` (not declared in the
dotfiles mise config) are also absent from nixpkgs; neither is a dotfiles mise
tool today.

### launchd agents

Declared in `nix/darwin.nix` under `launchd.user.agents` (labels
`dev.jonno.*`):

- `otelcol` (both profiles): `scripts/with-secrets OTEL_CF_ACCESS_CLIENT_ID OTEL_CF_ACCESS_CLIENT_SECRET -- ${pkgs.opentelemetry-collector-contrib}/bin/otelcol-contrib --config ~/.config/otelcol/config.yaml`.
- home: `hub` (with-secrets `--profile life` + `${mise shim}/hub serve`),
  `life-sync-watch` (`${pkgs.watchexec}/bin/watchexec … -- ~/src/btp/life/scripts/sync`),
  `life-sync` (`~/src/btp/life/scripts/sync`).
- work: `aspire-dashboard` (`${mise shim}/aspire …`), `hub` (with-secrets
  `--profile work` + `${mise shim}/hub serve`), `assistant-sync-watch` and
  `assistant-sync` (still `mise watch/run sync` in `~/src/assistant`; that
  checkout's tasks are not migrated yet).

No launchd PATH includes mise shims. `otelcol-contrib` and `watchexec` are
Nix store paths; `with-secrets` is the live checkout script. Two payloads are
explicit ticket-73 hold-backs: `hub` (`@btp/hub`, internal npm package, pinned
in ticket 73's global npm manifest) and `aspire` (no nixpkgs package). They
keep their current absolute mise shim paths with `TODO(btp/home#73)` comments.
`mise-history` (shell history watcher) is dropped: atuin already covers shell
history. `fnox-audit-rotate` was already removed with fnox in ticket 66.

Old `dev.mise.*` plists are stopped and removed by `scripts/darwin-switch`
before the switch, so the new agents do not run alongside them.

### direnv, bootstrap and devcontainer

- `programs.direnv` with `nix-direnv` is installed by home-manager;
  `.envrc` in the repository root is `use flake`.
- `bin/bootstrap` installs Determinate Nix (if missing), clones this repo,
  clones the mutable checkouts with `scripts/bootstrap-repos`, then applies
  the configuration: `scripts/darwin-switch <profile>` on macOS, or
  `home-manager switch --flake .#devcontainer` inside the devcontainer.
- `.devcontainer/devcontainer.json` uses the Nix devcontainer feature and
  runs `bin/bootstrap devcontainer`. `homeConfigurations.devcontainer` is the
  explicit Linux home-manager profile that replaces the old empty
  `mise.devcontainer.toml`. It is evaluated on macOS but built inside the
  Linux container.
- `.github/workflows/check.yml` installs Nix and runs
  `nix develop --command hk check --all`: hk, node and prettier now come from
  the flake devShell because they were removed from mise's `[tools]`.

## Consequences and operations

- Apply (human step, never run by an agent): `scripts/darwin-switch home`
  (or `just darwin-switch home`; build-only `just darwin-build home`).
- Rollback: `darwin-rebuild --rollback` (or `nix-env --rollback` for the
  previous system generation), then `git revert` the relevant commit; mise is
  still installed and holds the hold-backs, so the previous mise-declared
  state remains reachable. Old `dev.mise.*` plists are removed by the switch
  script and can be recreated by the old mise config if rolling back fully.
- `scripts/dotfiles-audit` must be run after adding/removing a tracked file in
  a managed directory; update `nix/dotfiles-manifest.nix` in the same change.
- Registered `~/.config/mise` files still link for the hold-back tools; after
  the switch, `mise prune` (previewed with `--dry-run`) can remove old
  installations and stale shims once you are happy with the Nix generation.
- Accepted post-switch verification: actual Homebrew activation, macOS
  defaults application, live launchd loading, and direnv allow on the new
  machine state cannot be proven by `darwin-rebuild build`; verify with
  `just shadowing-audit`, `just dotfiles-audit`, `hk check --all` and the live
  plist list after applying.
