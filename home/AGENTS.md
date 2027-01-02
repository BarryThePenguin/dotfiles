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

1Password is the single source of truth for secrets; secret names, 1Password
references and scopes are declared in
`~/src/btp/dotfiles/secretspec.toml` (exported as `SECRETSPEC_FILE`), and the
age key stays in the login keychain (`SOPS_AGE_KEY_CMD` in `.zshenv`; the
keychain service name is a historical convention). Agents invoke ordinary
tools and let each tool resolve its own credential:

- `npm`/`pnpm` read the generated user-level `~/.npmrc`.
- issue-tools resolves its Forgejo credential itself from
  `${XDG_CONFIG_HOME:-$HOME/.config}/issue-tools/credentials.json`.
- `doist` and issue-tools maps resolve the Todoist API token from the generated
  file at `${XDG_CONFIG_HOME:-$HOME/.config}/doist/todoist-token`.
- `ci status`, `ci wait` and `ci logs` use the generated read-only CI reader
  token at `${XDG_CONFIG_HOME:-$HOME/.config}/ci/woodpecker-token`;
  `ci trigger` is human-only and does not use that token.
- `pi` reads its generated provider auth from `~/.pi/agent/auth.json`.
- Third-party tools keep their native mechanisms: `gh` keychain, git
  credential helper, kube exec plugin, and harness OAuth/keychain logins.

No secret values belong in an agent shell or harness environment, or in any
command's environment passed to package lifecycle scripts. Estate-owned tools
follow one resolution contract: a non-empty explicit environment override
(for CI, hosted callers and tests — never the laptop agent default), then the
generated native file, then a clear error naming `refresh-secrets`. When a
command needs a declared secret that is not available natively, use the
`secretspec` skill's workflow:
`secretspec run --scope <scope> --reason "<why>" -- <command>` (live 1Password
with committed SOPS cache fallback); never print values. `ci` also accepts the
read-only `WOODPECKER_CI_READER_TOKEN` override for that path, while
`WOODPECKER_TOKEN` remains the human-only trigger token.

`just refresh-secrets` (in `~/src/btp/dotfiles`) is the only writer of the
generated native files. It writes atomically as 0600 files, prints names only,
leaves the prior file unchanged when any required secret fails to resolve, and
keeps generated files outside git and the Nix store. Run it explicitly on a
new machine and after rotation: update the 1Password item, then run
`just refresh-secrets`. `just verify-machine` checks that `~/.npmrc`,
`~/.config/issue-tools/credentials.json`, `~/.config/ci/woodpecker-token`,
`~/.config/doist/todoist-token` and `~/.pi/agent/auth.json` exist with mode
0600 without reading or comparing their values.

This model is least-privilege by default, not an OS boundary or containment:
same-UID agents can reach anything the human can if they go looking. Harness
permission rules and keychain prompts are accident reduction.

Nogon's MCP server is reached at `https://mcp.jonno.dev/nogon-mcp` through
agents-gateway with Pocket-ID OAuth in opencode, pi and codex, so those
clients need no token environment. `.mcp.json` still points at the direct
`https://search.jonno.dev/mcp` bearer entry using the existing placeholder
reference; the local doist server runs `doist-mcp` directly and reads the
generated doist token file itself.

SOPS/age caches remain the committed offline fallback for SecretSpec and
GitOps/at-rest cluster files. They are not a place to hand-edit secrets or a
reason to print values; use the `secretspec` skill, scopes and reasons for
secret access.

Harness credential matrix and evidence:
`~/src/btp/dotfiles/docs/agents/harness-credentials.md` (OpenCode, Claude Code
and Codex are harness-managed; `pi` gets a generated file; MCP configs are not
generated).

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
