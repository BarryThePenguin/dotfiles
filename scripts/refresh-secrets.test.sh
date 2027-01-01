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
  "op://Vault/Forgejo/token") printf 'forgejo-live-secret' ;;
  "op://Vault/OpenCode/token") printf 'opencode-live-secret' ;;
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
home_clean() { # home_clean <name> : only the two materialised files remain
  got="$(find "$HOME" -mindepth 1 -maxdepth 1 \
    ! -name .npmrc ! -name .wakatime.cfg -print)"
  t "$1" "" "$got"
}
no_values_leaked() { # no_values_leaked <name>
  local v leaked=0
  for v in npm-live-read-token-9f3a wakatime-secret-value \
    github-live-secret todoist-live-secret nogon-live-secret \
    forgejo-live-secret opencode-live-secret otel-id-live-secret \
    otel-secret-live-secret cf-account-live-id cf-hub-live-secret; do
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

if [ "$fail" = 0 ]; then echo "refresh-secrets test: PASS"; else echo "refresh-secrets test: FAIL"; fi
exit "$fail"
