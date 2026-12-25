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

## Git working tree

Repos may already contain unrelated unstaged or pre-staged changes (including
lockfiles). Stage only the paths you changed and check `git diff --cached`
before committing; use `git commit --only <paths>` rather than `git add -A` or
`git commit -a`.

## fnox

`fnox.toml` can be mostly ciphertext; use `fnox list`/`fnox profiles` or grep
secret names instead of reading the whole file.

The shell does not inherit fnox secrets. When a command needs a token or other
credential, run it as `fnox exec --only <NAME> -- <cmd>` (names from
`fnox list`; e.g. `fnox exec --only GITHUB_TOKEN -- gh …`). Commands that need
no secret run bare.

## References

- [Where artifacts live and how they age](~/.config/agents/artifact-families.md)
  — filing a note, looking for a past decision, deciding whether something is a
  runbook or a guide: name its family, home and citation here first.
- [Connectivity failures (DNS / laptop sleep)](~/.config/agents/connectivity.md)
- [Reading a past session (retro)](~/.config/agents/retro.md)
- [Checking CI (Woodpecker)](~/.config/agents/ci.md)
- [Research standards](~/.config/agents/research.md)
