#!/usr/bin/env bash
# shellcheck disable=SC2016 # single-quoted ${ checks are deliberate
# shellcheck disable=SC2088 # test descriptions quote the displayed ~/. paths
# Black-box tests for scripts/refresh-secrets. Hermetic: stubbed op and sops on
# a private PATH, temporary HOME and temp repo tree. No 1Password, no network,
# no real secrets.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ROOT="$TMP/root"
HOME="$TMP/home"
mkdir -p "$ROOT/dotfiles/scripts" "$ROOT/dotfiles/secrets" \
  "$ROOT/life/secrets" "$TMP/bin" "$TMP/tmp" "$HOME"
cp "$here/refresh-secrets" "$ROOT/dotfiles/scripts/refresh-secrets"
chmod +x "$ROOT/dotfiles/scripts/refresh-secrets"
RS="$ROOT/dotfiles/scripts/refresh-secrets"

cat >"$ROOT/dotfiles/scripts/op-map" <<'EOF'
GITHUB_TOKEN	op://Vault/GitHub/token
TODOIST_API_TOKEN	op://Vault/Todoist/token
NOGON__APP__ACCESS_TOKEN	op://Vault/Nogon/token
FORGEJO_NPM_TOKEN	op://Vault/Forgejo npm read/token
FORGEJO_TOKEN	op://Vault/Forgejo/token
WOODPECKER_CI_READER_TOKEN	op://Vault/Woodpecker CI Reader/token
OPENCODE_API_KEY	op://Vault/OpenCode/token
OTEL_CF_ACCESS_CLIENT_ID	op://Vault/OTLP/username
OTEL_CF_ACCESS_CLIENT_SECRET	op://Vault/OTLP/credential
CLOUDFLARE_ACCOUNT_ID	op://Vault/Cloudflare Account/password
CLOUDFLARE_HUB_TOKEN	op://Vault/Cloudflare Hub/token
EOF

cat >"$ROOT/dotfiles/secrets/wakatime.cfg.sops" <<'EOF'
[settings]
api_key = wakatime-secret-value
EOF
printf 'placeholder\n' >"$ROOT/dotfiles/secrets/dotfiles.env.sops"
printf 'placeholder\n' >"$ROOT/life/secrets/life.env.sops"

cat >"$TMP/bin/op" <<'EOF'
#!/bin/sh
printf 'op %s\n' "$*" >> "$STUB_LOG"
[ "${OP_MODE:-ok}" = ok ] || { echo "op: locked" >&2; exit 1; }
if [ "${OP_FAIL_REF:-}" = "$2" ]; then echo "op: failed" >&2; exit 1; fi
case "$2" in
  "op://Vault/GitHub/token") printf 'github-live-secret' ;;
  "op://Vault/Todoist/token") printf 'todoist-live-secret' ;;
  "op://Vault/Nogon/token") printf 'nogon-live-secret' ;;
  "op://Vault/Forgejo npm read/token")
    case "${NPM_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'npm-live-read-token-9f3a' ;;
    esac ;;
  "op://Vault/Forgejo/token")
    case "${FORGEJO_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'forgejo-live-secret' ;;
    esac ;;
  "op://Vault/Woodpecker CI Reader/token")
    case "${WOODPECKER_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'woodpecker-reader-live-token' ;;
    esac ;;
  "op://Vault/OpenCode/token")
    case "${OPENCODE_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'opencode-live-secret' ;;
    esac ;;
  "op://Vault/OTLP/username") printf 'otel-id-live-secret' ;;
  "op://Vault/OTLP/credential") printf 'otel-secret-live-secret' ;;
  "op://Vault/Cloudflare Account/password") printf 'cf-account-live-id' ;;
  "op://Vault/Cloudflare Hub/token") printf 'cf-hub-live-secret' ;;
  *) echo "op: item not found" >&2; exit 1 ;;
esac
EOF
cat >"$TMP/bin/sops" <<'EOF'
#!/bin/sh
printf 'sops %s\n' "$*" >> "$STUB_LOG"
[ "${SOPS_MODE:-ok}" = ok ] || { echo "sops: no key" >&2; exit 1; }
case "$1" in
  --encrypt)
    for last do :; done
    { printf 'ENC\n'; cat "$last"; } ;;
  -d)
    for last do :; done
    cat "$last" ;;
  *) echo "sops: unexpected args" >&2; exit 1 ;;
esac
EOF
chmod +x "$TMP/bin/op" "$TMP/bin/sops"

fail=0
# run [VAR=val ...] -- : VAR=val pairs join refresh-secrets's environment.
run() {
  local envs=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do envs+=("$1"); shift; done
  shift
  : >"$TMP/log"
  OUT="$(env -i PATH="$TMP/bin:/usr/bin:/bin" TMPDIR="$TMP/tmp" HOME="$HOME" \
    STUB_LOG="$TMP/log" ${envs[@]+"${envs[@]}"} "$RS" 2>"$TMP/err")"
  RC=$?
  ERR="$(cat "$TMP/err")"
  ALL="$OUT
$ERR"
}
t() { # t <name> <expected> <actual>
  if [ "$2" = "$3" ]; then
    printf '  ok    %s\n' "$1"
  else
    printf '  FAIL  %s: expected [%s] got [%s]\n' "$1" "$2" "$3"
    fail=1
  fi
}
ok() { printf '  ok    %s\n' "$1"; }
has() { # has <file> <needle> <name>
  if grep -qF -- "$2" "$1"; then ok "$3"; else
    printf '  FAIL  %s: missing [%s]\n' "$3" "$2"; fail=1; fi
}
lacks() { # lacks <file> <needle> <name>
  if grep -qF -- "$2" "$1"; then
    printf '  FAIL  %s: unexpected [%s]\n' "$3" "$2"; fail=1
  else ok "$3"; fi
}
out_has() { # out_has <needle> <name>
  if grep -qF -- "$1" <<<"$ALL"; then ok "$2"; else
    printf '  FAIL  %s: output missing [%s]\n%s\n' "$2" "$1" "$ALL"; fail=1; fi
}
err_has() { # err_has <needle> <name>
  if grep -qF -- "$1" <<<"$ERR"; then ok "$2"; else
    printf '  FAIL  %s: stderr missing [%s]: %s\n' "$2" "$1" "$ERR"; fail=1; fi
}
mode_of() { stat -c '%a' "$1" 2>/dev/null || stat -f %Lp "$1" 2>/dev/null; }
home_clean() { # home_clean <name> : only the materialised files remain
  got="$(find "$HOME" -mindepth 1 -maxdepth 1 \
    ! -name .npmrc ! -name .wakatime.cfg ! -name .config ! -name .pi -print)"
  t "$1" "" "$got"
  left="$(find "$HOME/.config/issue-tools" -mindepth 1 -name '.*' -print 2>/dev/null)"
  t "$1: no temp files in credentials dir" "" "$left"
  pil="$(find "$HOME/.pi/agent" -mindepth 1 -name '.*' -print 2>/dev/null)"
  t "$1: no temp files in pi auth dir" "" "$pil"
  cil="$(find "$HOME/.config/ci" -mindepth 1 -name '.*' -print 2>/dev/null)"
  t "$1: no temp files in ci token dir" "" "$cil"
}
no_values_leaked() { # no_values_leaked <name>
  local v leaked=0
  for v in npm-live-read-token-9f3a wakatime-secret-value \
    github-live-secret todoist-live-secret nogon-live-secret \
    forgejo-live-secret woodpecker-reader-live-token opencode-live-secret \
    otel-id-live-secret otel-secret-live-secret cf-account-live-id \
    cf-hub-live-secret; do
    if grep -qF -- "$v" <<<"$ALL"; then
      printf '  FAIL  %s: leaked [%s]\n' "$1" "$v"
      fail=1
      leaked=1
    fi
  done
  [ "$leaked" = 0 ] && ok "$1"
}

# --- successful refresh: literal npm config, caches and wakatime -----------
run --
t "refresh exits zero" 0 "$RC"
if [ -f "$HOME/.npmrc" ]; then ok "~/.npmrc exists"; else
  printf '  FAIL  ~/.npmrc exists\n'; fail=1; fi
t "~/.npmrc mode is 600" 600 "$(mode_of "$HOME/.npmrc")"
expected="$TMP/expected-npmrc"
cat >"$expected" <<'EOF'
registry=https://registry.npmjs.org/
@btp:registry=https://code.jonno.dev/api/packages/btp/npm/
//code.jonno.dev/api/packages/btp/npm/:_authToken=npm-live-read-token-9f3a
EOF
t "~/.npmrc is the literal read-only template" \
  "$(cat "$expected")" "$(cat "$HOME/.npmrc")"
lacks "$HOME/.npmrc" '${' "~/.npmrc has no variable interpolation"
has "$HOME/.npmrc" '_authToken=npm-live-read-token-9f3a' "~/.npmrc has literal token"
out_has "materialised ~/.npmrc: FORGEJO_NPM_TOKEN" "output names npm file and secret"

creds="$HOME/.config/issue-tools/credentials.json"
if [ -f "$creds" ]; then ok "issue-tools credentials file exists"; else
  printf '  FAIL  issue-tools credentials file exists\n'; fail=1; fi
t "issue-tools credentials mode is 600" 600 "$(mode_of "$creds")"
t "issue-tools credentials dir mode is 700" 700 "$(mode_of "$HOME/.config/issue-tools")"
expected_creds="$TMP/expected-credentials"
printf '{"code.jonno.dev":"forgejo-live-secret"}\n' >"$expected_creds"
t "issue-tools credentials are keyed by forge host" \
  "$(cat "$expected_creds")" "$(cat "$creds")"
out_has "materialised ~/.config/issue-tools/credentials.json: FORGEJO_TOKEN" \
  "output names issue-tools credentials file and secret"

ci_token="$HOME/.config/ci/woodpecker-token"
if [ -f "$ci_token" ]; then ok "ci token file exists"; else
  printf '  FAIL  ci token file exists\n'; fail=1; fi
t "ci token dir mode is 700" 700 "$(mode_of "$HOME/.config/ci")"
t "ci token file mode is 600" 600 "$(mode_of "$ci_token")"
t "ci token file is the literal reader token" woodpecker-reader-live-token \
  "$(cat "$ci_token")"
out_has "materialised ~/.config/ci/woodpecker-token: WOODPECKER_CI_READER_TOKEN" \
  "output names ci token file and secret"

pi_auth="$HOME/.pi/agent/auth.json"
if [ -f "$pi_auth" ]; then ok "pi auth file exists"; else
  printf '  FAIL  pi auth file exists\n'; fail=1; fi
t "pi auth file mode is 600" 600 "$(mode_of "$pi_auth")"
t "pi auth dir mode is 700" 700 "$(mode_of "$HOME/.pi/agent")"
t "pi auth opencode-go provider is api_key" api_key \
  "$(jq -r '.["opencode-go"].type' "$pi_auth")"
t "pi auth opencode-go key is the literal token" opencode-live-secret \
  "$(jq -r '.["opencode-go"].key' "$pi_auth")"
t "pi auth opencode provider is api_key" api_key \
  "$(jq -r '.opencode.type' "$pi_auth")"
t "pi auth opencode key is the literal token" opencode-live-secret \
  "$(jq -r '.opencode.key' "$pi_auth")"
lacks "$pi_auth" '${' "pi auth has no variable interpolation"
out_has "materialised ~/.pi/agent/auth.json: OPENCODE_API_KEY" \
  "output names pi auth file and secret"
no_values_leaked "output prints no secret values"

has "$ROOT/dotfiles/secrets/dotfiles.env.sops" "GITHUB_TOKEN=github-live-secret" \
  "dotfiles cache refreshed"
has "$ROOT/life/secrets/life.env.sops" "CLOUDFLARE_HUB_TOKEN=cf-hub-live-secret" \
  "life cache refreshed"
t "~/.wakatime.cfg mode is 600" 600 "$(mode_of "$HOME/.wakatime.cfg")"
t "~/.wakatime.cfg materialised from cache" \
  "$(cat "$ROOT/dotfiles/secrets/wakatime.cfg.sops")" "$(cat "$HOME/.wakatime.cfg")"
tmp_left="$(ls -A "$TMP/tmp")"
t "TMPDIR empty after refresh" "" "$tmp_left"
home_clean "no temp files left in HOME"

# --- XDG_CONFIG_HOME selects the generated ci token path --------------------
xdg="$TMP/xdg"
run XDG_CONFIG_HOME="$xdg" --
t "refresh with XDG_CONFIG_HOME exits zero" 0 "$RC"
t "ci token follows XDG_CONFIG_HOME" woodpecker-reader-live-token \
  "$(cat "$xdg/ci/woodpecker-token")"
t "ci token under XDG_CONFIG_HOME mode is 600" 600 \
  "$(mode_of "$xdg/ci/woodpecker-token")"
out_has "materialised $xdg/ci/woodpecker-token: WOODPECKER_CI_READER_TOKEN" \
  "output names the XDG ci token path and secret"

# --- atomic failure: prior ~/.npmrc bytes and mode survive ------------------
seed_npmrc() {
  printf '//old.example/:_authToken=old-secret-token\nregistry=https://old.example/\n' \
    >"$HOME/.npmrc"
  chmod 600 "$HOME/.npmrc"
  cp "$HOME/.npmrc" "$TMP/prior-npmrc"
}
npmrc_preserved() { # npmrc_preserved <name>
  if cmp -s "$HOME/.npmrc" "$TMP/prior-npmrc"; then ok "$1: bytes unchanged"; else
    printf '  FAIL  %s: prior ~/.npmrc changed\n' "$1"; fail=1; fi
  t "$1: mode still 600" 600 "$(mode_of "$HOME/.npmrc")"
}
seed_credentials() {
  mkdir -p "$HOME/.config/issue-tools"
  chmod 700 "$HOME/.config/issue-tools"
  printf '{"code.jonno.dev":"old-forgejo-token"}\n' \
    >"$HOME/.config/issue-tools/credentials.json"
  chmod 600 "$HOME/.config/issue-tools/credentials.json"
  cp "$HOME/.config/issue-tools/credentials.json" "$TMP/prior-credentials"
}
credentials_preserved() { # credentials_preserved <name>
  if cmp -s "$HOME/.config/issue-tools/credentials.json" \
    "$TMP/prior-credentials"; then
    ok "$1: bytes unchanged"
  else
    printf '  FAIL  %s: prior credentials file changed\n' "$1"; fail=1
  fi
  t "$1: mode still 600" 600 \
    "$(mode_of "$HOME/.config/issue-tools/credentials.json")"
}

seed_npmrc
run OP_FAIL_REF="op://Vault/Forgejo npm read/token" --
if [ "$RC" != 0 ]; then ok "failed op read exits non-zero"; else
  printf '  FAIL  failed op read exits non-zero: rc=0\n'; fail=1; fi
npmrc_preserved "failed op read"
err_has "FORGEJO_NPM_TOKEN" "failed op read error names secret"
err_has "~/.npmrc unchanged" "failed op read error names file"
no_values_leaked "failed op read prints no secret values"
home_clean "failed op read leaves no temp files in HOME"

seed_npmrc
run NPM_VALUE=empty --
if [ "$RC" != 0 ]; then ok "empty token exits non-zero"; else
  printf '  FAIL  empty token exits non-zero: rc=0\n'; fail=1; fi
npmrc_preserved "empty token"
err_has "FORGEJO_NPM_TOKEN" "empty token error names secret"
err_has "~/.npmrc unchanged" "empty token error names file"
no_values_leaked "empty token prints no secret values"

seed_npmrc
run NPM_VALUE=newline --
if [ "$RC" != 0 ]; then ok "newline token exits non-zero"; else
  printf '  FAIL  newline token exits non-zero: rc=0\n'; fail=1; fi
npmrc_preserved "newline token"
err_has "FORGEJO_NPM_TOKEN" "newline token error names secret"
err_has "~/.npmrc unchanged" "newline token error names file"
out_has "contains a newline" "newline token error names reason"
no_values_leaked "newline token prints no secret values"
home_clean "newline token leaves no temp files in HOME"

seed_credentials
run OP_FAIL_REF="op://Vault/Forgejo/token" --
if [ "$RC" != 0 ]; then ok "failed forgejo op read exits non-zero"; else
  printf '  FAIL  failed forgejo op read exits non-zero: rc=0\n'; fail=1; fi
credentials_preserved "failed forgejo op read"
err_has "FORGEJO_TOKEN" "failed forgejo op read error names secret"
err_has "~/.config/issue-tools/credentials.json unchanged" \
  "failed forgejo op read error names file"
no_values_leaked "failed forgejo op read prints no secret values"
home_clean "failed forgejo op read leaves no temp files in HOME"

seed_credentials
run FORGEJO_VALUE=empty --
if [ "$RC" != 0 ]; then ok "empty forgejo token exits non-zero"; else
  printf '  FAIL  empty forgejo token exits non-zero: rc=0\n'; fail=1; fi
credentials_preserved "empty forgejo token"
err_has "FORGEJO_TOKEN" "empty forgejo token error names secret"
err_has "~/.config/issue-tools/credentials.json unchanged" \
  "empty forgejo token error names file"
no_values_leaked "empty forgejo token prints no secret values"

seed_credentials
run FORGEJO_VALUE=newline --
if [ "$RC" != 0 ]; then ok "newline forgejo token exits non-zero"; else
  printf '  FAIL  newline forgejo token exits non-zero: rc=0\n'; fail=1; fi
credentials_preserved "newline forgejo token"
err_has "FORGEJO_TOKEN" "newline forgejo token error names secret"
err_has "~/.config/issue-tools/credentials.json unchanged" \
  "newline forgejo token error names file"
out_has "contains a newline" "newline forgejo token error names reason"
no_values_leaked "newline forgejo token prints no secret values"
home_clean "newline forgejo token leaves no temp files in HOME"

# --- ci reader token: prior file bytes and mode survive failure -------------
ci_token="$HOME/.config/ci/woodpecker-token"
seed_ci_token() {
  mkdir -p "$HOME/.config/ci"
  chmod 700 "$HOME/.config/ci"
  printf 'old-ci-reader-token\n' >"$ci_token"
  chmod 600 "$ci_token"
  cp "$ci_token" "$TMP/prior-ci-token"
}
ci_token_preserved() { # ci_token_preserved <name>
  if cmp -s "$ci_token" "$TMP/prior-ci-token"; then
    ok "$1: bytes unchanged"
  else
    printf '  FAIL  %s: prior ci token changed\n' "$1"; fail=1
  fi
  t "$1: mode still 600" 600 "$(mode_of "$ci_token")"
}
ci_failure() { # ci_failure <name> <env-pair>
  seed_ci_token
  run "$2" --
  if [ "$RC" != 0 ]; then ok "$1 exits non-zero"; else
    printf '  FAIL  %s exits non-zero: rc=0\n' "$1"; fail=1; fi
  ci_token_preserved "$1"
  err_has "WOODPECKER_CI_READER_TOKEN" "$1 error names secret"
  err_has "~/.config/ci/woodpecker-token unchanged" "$1 error names file"
  no_values_leaked "$1 prints no secret values"
  home_clean "$1 leaves no temp files in HOME"
}

ci_failure "failed woodpecker op read" \
  "OP_FAIL_REF=op://Vault/Woodpecker CI Reader/token"
ci_failure "empty woodpecker token" "WOODPECKER_VALUE=empty"
ci_failure "newline woodpecker token" "WOODPECKER_VALUE=newline"
out_has "contains a newline" "newline woodpecker token error names reason"

# --- pi auth: preserve unrelated harness entries, merge managed providers ---
pi_auth="$HOME/.pi/agent/auth.json"
seed_pi_auth() {
  mkdir -p "$HOME/.pi/agent"
  chmod 700 "$HOME/.pi/agent"
  cat >"$pi_auth" <<'EOF'
{
  "anthropic": {
    "type": "oauth",
    "access": "existing-oauth-access",
    "refresh": "existing-oauth-refresh",
    "expires": 1770000000000
  },
  "opencode-go": {
    "type": "api_key",
    "key": "stale-opencode-key"
  }
}
EOF
  chmod 600 "$pi_auth"
  cp "$pi_auth" "$TMP/prior-pi-auth"
}
pi_auth_preserved() { # pi_auth_preserved <name>
  if cmp -s "$pi_auth" "$TMP/prior-pi-auth"; then
    ok "$1: bytes unchanged"
  else
    printf '  FAIL  %s: prior pi auth changed\n' "$1"; fail=1
  fi
  t "$1: mode still 600" 600 "$(mode_of "$pi_auth")"
}

seed_pi_auth
run --
t "refresh with existing pi auth exits zero" 0 "$RC"
t "existing oauth entry type preserved" oauth \
  "$(jq -r '.anthropic.type' "$pi_auth")"
t "existing oauth entry access preserved" existing-oauth-access \
  "$(jq -r '.anthropic.access' "$pi_auth")"
t "existing oauth entry refresh preserved" existing-oauth-refresh \
  "$(jq -r '.anthropic.refresh' "$pi_auth")"
t "existing oauth entry expiry preserved" 1770000000000 \
  "$(jq -r '.anthropic.expires' "$pi_auth")"
t "managed opencode-go key replaced" opencode-live-secret \
  "$(jq -r '.["opencode-go"].key' "$pi_auth")"
t "managed opencode entry added" opencode-live-secret \
  "$(jq -r '.opencode.key' "$pi_auth")"
lacks "$pi_auth" "stale-opencode-key" "stale managed key removed"
t "merged pi auth mode is 600" 600 "$(mode_of "$pi_auth")"
t "merged pi auth dir mode is 700" 700 "$(mode_of "$HOME/.pi/agent")"
no_values_leaked "merged pi auth prints no secret values"

seed_pi_auth
run OP_FAIL_REF="op://Vault/OpenCode/token" --
if [ "$RC" != 0 ]; then ok "failed opencode op read exits non-zero"; else
  printf '  FAIL  failed opencode op read exits non-zero: rc=0\n'; fail=1; fi
pi_auth_preserved "failed opencode op read"
err_has "OPENCODE_API_KEY" "failed opencode op read error names secret"
err_has "~/.pi/agent/auth.json unchanged" \
  "failed opencode op read error names file"
no_values_leaked "failed opencode op read prints no secret values"
home_clean "failed opencode op read leaves no temp files in HOME"

seed_pi_auth
run OPENCODE_VALUE=empty --
if [ "$RC" != 0 ]; then ok "empty opencode token exits non-zero"; else
  printf '  FAIL  empty opencode token exits non-zero: rc=0\n'; fail=1; fi
pi_auth_preserved "empty opencode token"
err_has "OPENCODE_API_KEY" "empty opencode token error names secret"
err_has "~/.pi/agent/auth.json unchanged" "empty opencode token error names file"
no_values_leaked "empty opencode token prints no secret values"

seed_pi_auth
run OPENCODE_VALUE=newline --
if [ "$RC" != 0 ]; then ok "newline opencode token exits non-zero"; else
  printf '  FAIL  newline opencode token exits non-zero: rc=0\n'; fail=1; fi
pi_auth_preserved "newline opencode token"
err_has "OPENCODE_API_KEY" "newline opencode token error names secret"
err_has "~/.pi/agent/auth.json unchanged" \
  "newline opencode token error names file"
out_has "contains a newline" "newline opencode token error names reason"
no_values_leaked "newline opencode token prints no secret values"
home_clean "newline opencode token leaves no temp files in HOME"

printf '{"opencode-go":' >"$pi_auth"
chmod 600 "$pi_auth"
cp "$pi_auth" "$TMP/prior-pi-auth"
run --
if [ "$RC" != 0 ]; then ok "malformed existing pi auth exits non-zero"; else
  printf '  FAIL  malformed existing pi auth exits non-zero: rc=0\n'; fail=1; fi
pi_auth_preserved "malformed existing pi auth"
err_has "~/.pi/agent/auth.json unchanged" \
  "malformed existing pi auth error names file"
no_values_leaked "malformed existing pi auth prints no secret values"
home_clean "malformed existing pi auth leaves no temp files in HOME"

printf '[]\n' >"$pi_auth"
chmod 600 "$pi_auth"
cp "$pi_auth" "$TMP/prior-pi-auth"
run --
if [ "$RC" != 0 ]; then ok "non-object existing pi auth exits non-zero"; else
  printf '  FAIL  non-object existing pi auth exits non-zero: rc=0\n'; fail=1; fi
pi_auth_preserved "non-object existing pi auth"
err_has "~/.pi/agent/auth.json unchanged" \
  "non-object existing pi auth error names file"
no_values_leaked "non-object existing pi auth prints no secret values"
home_clean "non-object existing pi auth leaves no temp files in HOME"

if [ "$fail" = 0 ]; then echo "refresh-secrets test: PASS"; else echo "refresh-secrets test: FAIL"; fi
exit "$fail"
