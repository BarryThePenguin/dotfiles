# 0002 — Machine tool ownership after mise and fnox

Status: Accepted. Implemented in btp/home#73 (part of btp/home#65).

## Context

[0001](0001-adopt-nix-darwin.md) moved the machine into nix-darwin and
home-manager but left a shrinking mise hold-back list for tools nixpkgs lacked
or lagged behind, plus the internal `@btp` npm packages. Ticket 73 gives every
remaining tool exactly one owner and removes mise and fnox from the machine.

## Decision

- **Nix** owns the tools in `nix/packages.nix`, including `usage`, `hk`,
  `nodejs_26`, `go`, `cargo`, `dotnet-sdk_11` and `opentelemetry-collector-contrib`.
- **Homebrew** (declared in `nix/homebrew.nix`) owns the machine-only gaps with
  a formula or cask: `podman` (nixpkgs' Darwin build fails in
  `gfxstream-0.1.2`), `workmux`, `dekit`, `awscli`, `coderabbit` (work cask),
  and `flux-operator` from the `controlplaneio-fluxcd/tap` tap (home).
- **The global npm manifest** (`package.json` + `package-lock.json`, installed
  by `scripts/install-npm-tools` into `~/.local/share/npm-global`) owns the 19
  `@btp/*` packages including `hub`, plus `@typespec/compiler`,
  `@opencode/browse`, `@opencode/cli`, `@anthropic-ai/claude-code`,
  `@openai/codex`, `@earendil-works/pi-coding-agent`, `@augmentcode/auggie`,
  `vite-plus`, `knip` and `@knip/mcp`. The npm pin replaces the old
  `auto_update = latest` behaviour; opencode, Claude Code and Codex have their
  self-update settings disabled so Renovate owns version movement.
- **The .NET tool manifest** (`.config/dotnet-tools.json`, installed by
  `scripts/install-dotnet-tools` into `~/.local/share/dotnet-tools` on the work
  profile) owns `dotnet-ef` 11.0.1 and `Aspire.Cli` 17.0.2. Aspire's launchd
  dashboard runs from that deterministic path.
- **A small derivation** (`nix/twg.nix`) owns `twg`: the Atlassian CLI has no
  Homebrew, npm, crates or nixpkgs channel, only a checksummed vendor binary.
  It is the only self-owned derivation.
- **Dropped:** `aube` (no remaining machine consumer once npm owns the npm
  CLIs), `mr-boxington` (homelab Rust CI cache plumbing, not machine state),
  and `signoz-mcp-server` (dormant, no consumer).
- **Removed:** the three `.config/mise/*.toml` files, mise lockfiles and lock
  sidecars, the `.config/mise` dotfile link, mise shell hooks/completions, the
  mise MCP server entries, the mise `dev.mise.*` launchd cleanup, the
  obsolete Nix-vs-mise shadowing audit, and the stale `assistant-sync` agents
  (their checkout has no sync task). The fnox keychain identity in
  `SOPS_AGE_KEY_CMD` stays as the one allowlisted historical survivor.

The verification gate `scripts/verify-machine` (`just verify-machine`) fails if
any mise or fnox configuration file, binary, shim-dir reference or launchd
reference remains, and positively evaluates the declared Nix profiles, the
Homebrew declarative lists and the npm manifest/installed prefix. Its hermetic
fixture test (`scripts/verify-machine.test.sh`) is wired into `hk check --all`.

## Consequences

- `scripts/darwin-switch` defaults to `home` and no longer reads mise's profile
  file. `bin/bootstrap` runs the npm install step after the switch and the
  .NET install step on work.
- Final apply on a machine that still has the old tool installed is deferred
  until per-repo devShells (ticket 74) have rolled out: after switching, remove
  `~/.local/bin/mise`, `~/.local/bin/mise.global.toml`, `~/.local/share/mise`,
  `~/.local/state/mise`, `~/.cache/mise` and any leftover `~/.config/mise`
  files. Until those are removed `just verify-machine` correctly reports the
  residue.
