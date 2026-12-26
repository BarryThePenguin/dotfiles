# Dotfiles operational recipes. Bash logic lives in scripts/; simple commands
# delegate straight to their CLI.

# Probe laptop network + clusters; run first when any tool fails (laptop slept).
net-check *args:
    @scripts/net-check {{args}}

# Repair the post-sleep macOS resolver, then re-run the probe.
net-fix:
    @scripts/net-fix
    @scripts/net-check

# Dump an agent session's user messages + tool calls for a retro (default: current session).
retro-dump-session *args:
    @scripts/retro-dump-session {{args}}

# Re-fetch vendored skills at the commits pinned in skills.toml, and prune the ones no longer wanted.
skills-sync *args:
    @skills sync {{args}}

# Re-pin vendored skills to each source's default branch and re-fetch.
skills-update *args:
    @skills update {{args}}

# Show where to install the browse browser extension.
browse-extension *args:
    @browse extension {{args}}

# Pair the browse browser extension with this machine's relay.
browse-pair *args:
    @browse pair {{args}}
