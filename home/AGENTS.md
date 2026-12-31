# AGENTS.md

## Tool CLI Routing

Determine the forge from the origin remote of the current repo, then route all
issue/PR/MR references and URLs through the matching tool:

- GitHub (github.com) → `gh`
- GitLab (gitlab.com or self-hosted) → `glab`
- Forgejo (*.jonno.dev) → `fj` (`fj issue view --remote origin <id>`; `--repo` is not a flag)

A bare `#123` refers to the current repo's forge.

## Shell

The `shell` tool runs zsh, which does not word-split unquoted variables: in
`for q in "a b" "c d"; do cmd $q; done`, `$q` arrives as one word. Put
multi-step logic in a script with a `#!/usr/bin/env bash` shebang and run that,
or wrap the loop in `bash -c '...'`; at minimum quote and loop over an array.

Agent shells start with the slim machine PATH; a repo's toolchain comes from
its flake devShell. Target another project with the shell tool's `workdir`
(or start a subagent in that project) instead of `cd repo && …`. When working
from `home`, do not start work in the planning root and change directories
into a project. If a repo tool is missing, check that `workdir` points inside
that repo; a custom or modified `.envrc` still needs `direnv allow`.

## Git working tree

Repos may already contain unrelated unstaged or pre-staged changes (including
lockfiles). Stage only the paths you changed and check `git diff --cached`
before committing; use `git commit --only <paths>` rather than `git add -A` or
`git commit -a`.

## Secrets

1Password is the single source of truth for secrets. `op read` resolves a live
value, and the age key stays in the login keychain (`SOPS_AGE_KEY_CMD` in
`.zshenv`; the keychain service name is a historical convention). Secret names
and their 1Password references live in `scripts/op-map`.

The shell does not inherit secrets. When a command needs a token or other
credential, run it as
`~/src/btp/dotfiles/scripts/with-secrets <NAME>... -- <cmd>`
(or `with-secrets` on PATH in interactive shells; e.g.
`with-secrets GITHUB_TOKEN -- gh …`). Commands that need no secret run bare.

`with-secrets` tries live `op read` first and falls back to committed
SOPS/age caches when 1Password is locked or offline: the dotfiles cache by
default, plus the life cache with `--profile life` or the work cache with
`--profile work` (`--cache FILE` selects explicit caches; `--live` and
`--cached` force a source). Only the named secrets enter the environment.
`--as-file [VAR=]NAME` writes a secret to a private temporary file under
`$TMPDIR`, exports its path as `VAR` (default `NAME`), and removes it when the
command exits, including on failure. If neither source resolves a named secret
the wrapper exits non-zero naming the secret and never runs the command.

Refresh the caches from 1Password with
`~/src/btp/dotfiles/scripts/refresh-secrets`; it prints only names and also
materialises `~/.wakatime.cfg` from `secrets/wakatime.cfg.sops`. Caches are
ciphertext: never commit plaintext. `~/.npmrc` interpolates
`FORGEJO_NPM_TOKEN`, so run npm as
`with-secrets FORGEJO_NPM_TOKEN -- npm …`.

Remote MCP servers that read `NOGON__APP__ACCESS_TOKEN` from the environment
(the nogon server in opencode, pi, codex and `.mcp.json`) need their client
launched through `with-secrets NOGON__APP__ACCESS_TOKEN -- <client>`; the local
doist server already runs through the wrapper.

Accepted losses from the previous secret broker: its audit log, generic lease
listing, secret scan command and MCP `request_secret` tool. No replacement is
provided; use 1Password directly for those needs.

## Machine state

Packages, macOS defaults, Homebrew casks/apps, launchd agents and dotfile links
are declared in the Nix flake at `~/src/btp/dotfiles` (`flake.nix`,
`nix/`). Machine-only gaps also use the global npm manifest (`package.json`)
and the .NET tool manifest (`.config/dotnet-tools.json`). Apply a profile with
`just darwin-switch home` (or `work`); after moving a dotfile or tool, run
`just dotfiles-audit` and `just verify-machine`. Decisions live in
`~/src/btp/dotfiles/docs/adr/`.

## References

- [Where artifacts live and how they age](~/.config/agents/artifact-families.md)
  — filing a note, looking for a past decision, deciding whether something is a
  runbook or a guide: name its family, home and citation here first.
- [Connectivity failures (DNS / laptop sleep)](~/.config/agents/connectivity.md)
- [Reading a past session (retro)](~/.config/agents/retro.md)
- [Checking CI (Woodpecker)](~/.config/agents/ci.md)
- [Research standards](~/.config/agents/research.md)
