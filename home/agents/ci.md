# Checking CI (Woodpecker)

Use the `ci` command (ci-cli, installed globally) instead of polling
`woodpecker-cli` directly — it waits, parses, strips ANSI, and fetches the
failing step's logs in one call, returning an exit code:

    ci status          # what CI is doing for this branch, failing step named
    ci wait            # block until HEAD's pipeline ends: 0 pass, 1 fail, 3 running
    ci logs            # the failing steps' logs, ANSI stripped

`ci wait` selects the pipeline for HEAD's exact commit, so after a push it
answers "did my push pass?". `CI_PIPELINE=<n>`, `CI_REPO`, `CI_BRANCH`,
`CI_TIMEOUT` and `CI_POLL` override; `ci <command> --help` documents the rest.

`ci` resolves its token itself: a non-empty `WOODPECKER_TOKEN` override first
(for CI, hosted callers and tests — not the laptop agent default), then a
non-empty read-only `WOODPECKER_CI_READER_TOKEN` (for SecretSpec-scoped agent
commands), then the generated read-only CI reader token at
`${XDG_CONFIG_HOME:-$HOME/.config}/ci/woodpecker-token`, and otherwise fails
with an error naming `refresh-secrets`. The reader token comes from dotfiles'
`just refresh-secrets` and works for `ci status`, `ci wait` and `ci logs`;
`ci trigger` is human-only, refuses both reader-token routes, and needs a human
`WOODPECKER_TOKEN`. `ci` never reads `woodpecker-cli`'s keychain entry.
