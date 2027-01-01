#!/usr/bin/env bash
# Hermetic fixture tests for scripts/verify-machine. The gate must reject
# legacy configuration, binaries, shim directories, repo text and launchd
# references, while allowlisting the historical keychain identity and dated
# ADR/investigation prose, and it must positively require the declared Nix,
# Homebrew, npm manifest and .NET tool state to resolve.
set -uo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/verify-machine"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

repo="$tmp/repo"
planning="$tmp/planning"
home="$tmp/home"
npm="$tmp/npm"
dotnet="$tmp/dotnet"
launch="$tmp/launch"
bindir="$tmp/bin"
mkdir -p "$repo/.config" "$repo/docs/adr" "$repo/docs/investigations" \
  "$planning/docs/adr" "$planning/docs/investigations" \
  "$home" "$launch" "$bindir" "$npm/node_modules/@btp/hub" \
  "$npm/node_modules/.bin" "$dotnet"

cat >"$repo/package.json" <<'EOF'
{
  "name": "fixture",
  "private": true,
  "dependencies": {
    "@btp/hub": "1.0.0"
  }
}
EOF
cat >"$repo/package-lock.json" <<'EOF'
{
  "name": "fixture",
  "lockfileVersion": 3,
  "packages": {
    "": {
      "name": "fixture",
      "dependencies": {
        "@btp/hub": "1.0.0"
      }
    }
  }
}
EOF
cat >"$repo/.config/dotnet-tools.json" <<'EOF'
{
  "version": 1,
  "isRoot": true,
  "tools": {
    "aspire.cli": {
      "version": "17.0.2",
      "commands": ["aspire"]
    }
  }
}
EOF
cat >"$repo/.zshenv" <<'EOF'
export SOPS_AGE_KEY_CMD="security find-generic-password -s fnox -a age-key -w"
EOF
cat >"$repo/docs/adr/0001-old.md" <<'EOF'
Historical ADR prose about mise and fnox shims.
EOF
cat >"$repo/docs/investigations/2026-12-26-old.md" <<'EOF'
Historical investigation prose about mise and fnox.
EOF
cat >"$repo/README.md" <<'EOF'
A promise to optimise the premise, no legacy tool names here.
EOF
cat >"$planning/config.toml" <<'EOF'
name = "home"

[standard]
mise = false
EOF
cat >"$planning/docs/adr/0001-old.md" <<'EOF'
Historical ADR prose about mise and fnox commands.
EOF
cat >"$planning/docs/investigations/2026-12-26-old.md" <<'EOF'
Historical investigation prose about mise and fnox.
EOF
cat >"$planning/README.md" <<'EOF'
Planning surface; no legacy tool names here.
EOF

printf '//code.jonno.dev/api/packages/btp/npm/:_authToken=fixture-read-token\n' \
  >"$home/.npmrc"
chmod 600 "$home/.npmrc"
mkdir -p "$home/.config/issue-tools"
printf '{"code.jonno.dev":"fixture-forge-token"}\n' \
  >"$home/.config/issue-tools/credentials.json"
chmod 600 "$home/.config/issue-tools/credentials.json"
mkdir -p "$home/.pi/agent"
chmod 700 "$home/.pi/agent"
printf '{"opencode-go":{"type":"api_key","key":"fixture-pi-token"},"opencode":{"type":"api_key","key":"fixture-pi-token"}}\n' \
  >"$home/.pi/agent/auth.json"
chmod 600 "$home/.pi/agent/auth.json"
mkdir -p "$home/.config/ci"
chmod 700 "$home/.config/ci"
printf 'fixture-ci-reader-token\n' >"$home/.config/ci/woodpecker-token"
chmod 600 "$home/.config/ci/woodpecker-token"
mkdir -p "$home/.config/doist"
chmod 700 "$home/.config/doist"
printf 'fixture-todoist-token\n' >"$home/.config/doist/todoist-token"
chmod 600 "$home/.config/doist/todoist-token"

cat >"$npm/node_modules/@btp/hub/package.json" <<'EOF'
{
  "name": "@btp/hub",
  "version": "1.0.0",
  "bin": {
    "hub": "cli.js"
  }
}
EOF
printf '#!/bin/sh\n' >"$npm/node_modules/.bin/hub"
chmod +x "$npm/node_modules/.bin/hub"
printf '#!/bin/sh\n' >"$dotnet/aspire"
chmod +x "$dotnet/aspire"

cat >"$bindir/nix" <<'EOF'
#!/usr/bin/env bash
args="$*"
[ "${FAKE_NIX_FAIL:-0}" = 1 ] && { echo "fake nix eval failure" >&2; exit 1; }
if [ "${FAKE_NIX_EMPTY_HOMEBREW:-0}" = 1 ]; then
  case "$args" in
    *homebrew.brews* | *homebrew.casks* | *homebrew.taps*) echo '[]'; exit 0 ;;
  esac
fi
case "$args" in
  *darwinConfigurations.home.config.system.build.toplevel.drvPath*) echo "/nix/store/fake-home.drv" ;;
  *darwinConfigurations.work.config.system.build.toplevel.drvPath*) echo "/nix/store/fake-work.drv" ;;
  *darwinConfigurations.home.config.homebrew.brews*) echo '["podman","workmux"]' ;;
  *darwinConfigurations.home.config.homebrew.casks*) echo '["1password"]' ;;
  *darwinConfigurations.home.config.homebrew.taps*) echo '["controlplaneio-fluxcd/tap"]' ;;
  *darwinConfigurations.work.config.homebrew.brews*) echo '["podman","awscli"]' ;;
  *darwinConfigurations.work.config.homebrew.casks*) echo '["coderabbit"]' ;;
  *darwinConfigurations.work.config.homebrew.taps*) echo '["showpad/gitlab"]' ;;
  *) echo "unexpected nix args: $args" >&2; exit 2 ;;
esac
EOF
chmod +x "$bindir/nix"

fail=0
OUT=""
RC=0
run() {
  local envs=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do
    envs+=("$1")
    shift
  done
  shift
  OUT="$(env HOME="$home" XDG_CONFIG_HOME="$home/.config" REPO_ROOT="$repo" \
    PLANNING_REPO="$planning" NPM_GLOBAL_PREFIX="$npm" \
    DOTNET_TOOLS_DIR="$dotnet" LAUNCH_AGENTS_DIR="$launch" \
    NIX_BIN="$bindir/nix" PATH="$bindir:$PATH" \
    ${envs[@]+"${envs[@]}"} "$script" 2>&1)"
  RC=$?
}
expect_pass() { # expect_pass <name>
  if [ "$RC" = 0 ] && grep -qF 'verify-machine: PASS' <<<"$OUT"; then
    printf '  ok    %s\n' "$1"
  else
    printf '  FAIL  %s: expected pass, rc=%s\n%s\n' "$1" "$RC" "$OUT"
    fail=1
  fi
}
expect_fail() { # expect_fail <name> <needle>
  if [ "$RC" != 0 ] && grep -qF 'verify-machine: FAIL' <<<"$OUT" &&
    grep -qF -- "$2" <<<"$OUT"; then
    printf '  ok    %s\n' "$1"
  else
    printf '  FAIL  %s: expected fail with [%s], rc=%s\n%s\n' "$1" "$2" "$RC" "$OUT"
    fail=1
  fi
}

run --
expect_pass "clean fixture"

printf 'use ~/.local/bin/mise here\n' >"$repo/notes.txt"
run --
expect_fail "repo legacy reference" "notes.txt"
rm -f "$repo/notes.txt"

printf 'fnox get FORGEJO_TOKEN\n' >"$repo/notes-fnox.txt"
run --
expect_fail "repo fnox command reference" "notes-fnox.txt"
rm -f "$repo/notes-fnox.txt"

cp "$repo/.zshenv" "$tmp/zshenv.bak"
cat >>"$repo/.zshenv" <<'EOF'
export PATH="$HOME/.local/share/mise/shims:$PATH"
EOF
run --
expect_fail "shell config shim reference" ".zshenv"
mv "$tmp/zshenv.bak" "$repo/.zshenv"

mkdir -p "$repo/.config/mise"
run --
expect_fail "repo legacy config directory" "legacy configuration file in repo"
rm -rf "$repo/.config/mise"

printf 'use mise task here\n' >"$planning/notes.txt"
run --
expect_fail "planning repo legacy reference" "planning/notes.txt"
rm -f "$planning/notes.txt"

printf 'fnox get TOKEN\n' >"$planning/commands.md"
run --
expect_fail "planning repo fnox reference" "planning/commands.md"
rm -f "$planning/commands.md"

mkdir -p "$planning/.config/mise"
run --
expect_fail "planning legacy config directory" "legacy configuration file in planning home"
rm -rf "$planning/.config/mise"

touch "$planning/mise.toml"
run --
expect_fail "planning legacy config file" "legacy configuration file in planning home"
rm -f "$planning/mise.toml"

cp "$planning/config.toml" "$tmp/planning-config.bak"
printf 'mise = true\n' >"$planning/config.toml"
run --
expect_fail "planning config mise=true is legacy" "planning/config.toml"
mv "$tmp/planning-config.bak" "$planning/config.toml"

run --
expect_pass "planning config mise=false is allowed"

rm -f "$home/.npmrc"
run --
expect_fail "missing native npm configuration" "generated native credential missing"
printf '//code.jonno.dev/api/packages/btp/npm/:_authToken=other-token\n' >"$home/.npmrc"
chmod 600 "$home/.npmrc"
run --
expect_pass "native credential content is not compared"

chmod 644 "$home/.npmrc"
run --
expect_fail "native npm configuration mode drift" "expected 0600"
chmod 600 "$home/.npmrc"

creds="$home/.config/issue-tools/credentials.json"
rm -f "$creds"
run --
expect_fail "missing issue-tools credentials file" "generated native credential missing"
printf '{"code.jonno.dev":"other-token"}\n' >"$creds"
chmod 600 "$creds"
run --
expect_pass "issue-tools credential content is not compared"
chmod 644 "$creds"
run --
expect_fail "issue-tools credentials mode drift" "expected 0600"
chmod 600 "$creds"
printf '{"code.jonno.dev":"fixture-forge-token"}\n' >"$creds"
chmod 600 "$creds"

todoist_token="$home/.config/doist/todoist-token"
rm -f "$todoist_token"
run --
expect_fail "missing doist token file" "generated native credential missing"
printf 'other-todoist-token\n' >"$todoist_token"
chmod 600 "$todoist_token"
run --
expect_pass "doist token content is not compared"
chmod 644 "$todoist_token"
run --
expect_fail "doist token mode drift" "expected 0600"
printf 'fixture-todoist-token\n' >"$todoist_token"
chmod 600 "$todoist_token"

ci_token="$home/.config/ci/woodpecker-token"
rm -f "$ci_token"
run --
expect_fail "missing ci token file" "generated native credential missing"
printf 'other-ci-reader-token\n' >"$ci_token"
chmod 600 "$ci_token"
run --
expect_pass "ci token content is not compared"
chmod 644 "$ci_token"
run --
expect_fail "ci token mode drift" "expected 0600"
printf 'fixture-ci-reader-token\n' >"$ci_token"
chmod 600 "$ci_token"

pi_auth="$home/.pi/agent/auth.json"
rm -f "$pi_auth"
run --
expect_fail "missing pi auth file" "generated native credential missing"
printf '{"opencode-go":{"type":"api_key","key":"other-pi-token"}}\n' >"$pi_auth"
chmod 600 "$pi_auth"
run --
expect_pass "pi auth content is not compared"
chmod 644 "$pi_auth"
run --
expect_fail "pi auth mode drift" "expected 0600"
printf '{"opencode-go":{"type":"api_key","key":"fixture-pi-token"},"opencode":{"type":"api_key","key":"fixture-pi-token"}}\n' >"$pi_auth"
chmod 600 "$pi_auth"

mkdir -p "$home/.config/mise"
run --
expect_fail "home legacy config directory" "legacy configuration or binary present"
rm -rf "$home/.config/mise"

mkdir -p "$home/.local/bin"
printf '#!/bin/sh\n' >"$home/.local/bin/mise"
run --
expect_fail "home legacy binary" "legacy configuration or binary present"
rm -rf "$home/.local/bin"

mkdir -p "$home/.local/share/mise/shims"
run --
expect_fail "home shim directory" "legacy configuration or binary present"
rm -rf "$home/.local/share"
rmdir "$home/.local" 2>/dev/null || true

cat >"$launch/dev.mise.hub.plist" <<'EOF'
<plist><dict></dict></plist>
EOF
run --
expect_fail "legacy launchd agent filename" "legacy launchd agent present"
rm -f "$launch/dev.mise.hub.plist"

cat >"$launch/dev.fnox.hub.plist" <<'EOF'
<plist><dict></dict></plist>
EOF
run --
expect_fail "legacy fnox launchd agent filename" "legacy launchd agent present"
rm -f "$launch/dev.fnox.hub.plist"

cat >"$launch/dev.jonno.hub.plist" <<'EOF'
<plist><dict><key>ProgramArguments</key><array><string>/Users/jonno/.local/share/mise/shims/hub</string></array></dict></plist>
EOF
run --
expect_fail "launchd payload shim reference" "dev.jonno.hub.plist"
rm -f "$launch/dev.jonno.hub.plist"

cat >"$launch/dev.jonno.hub.plist" <<'EOF'
<plist><dict><key>ProgramArguments</key><array><string>/Users/jonno/.local/share/npm-global/node_modules/.bin/hub</string></array></dict></plist>
EOF
run --
expect_pass "clean launchd payload"
rm -f "$launch/dev.jonno.hub.plist"

run FAKE_NIX_FAIL=1 --
expect_fail "broken Nix evaluation" "does not evaluate"

run FAKE_NIX_EMPTY_HOMEBREW=1 --
expect_fail "empty Homebrew declaration" "not a non-empty string array"

sed -i.bak 's/"version": "1.0.0"/"version": "1.0.1"/' "$npm/node_modules/@btp/hub/package.json"
run --
expect_fail "installed npm version drift" "manifest pins 1.0.0"
mv "$npm/node_modules/@btp/hub/package.json.bak" "$npm/node_modules/@btp/hub/package.json"

rm -f "$npm/node_modules/.bin/hub"
run --
expect_fail "missing npm bin" "@btp/hub"
printf '#!/bin/sh\n' >"$npm/node_modules/.bin/hub"
chmod +x "$npm/node_modules/.bin/hub"

sed -i.bak 's/"@btp\/hub": "1.0.0"/"@btp\/hub": "1.0.1"/' "$repo/package-lock.json"
run --
expect_fail "lockfile drift" "dependencies differ"
mv "$repo/package-lock.json.bak" "$repo/package-lock.json"

rm -f "$dotnet/aspire"
run --
expect_fail "missing dotnet tool command" "dotnet tool command missing"
printf '#!/bin/sh\n' >"$dotnet/aspire"
chmod +x "$dotnet/aspire"

run --
expect_pass "clean fixture again"

if [ "$fail" = 0 ]; then
  echo "verify-machine test: PASS"
else
  echo "verify-machine test: FAIL"
fi
exit "$fail"
