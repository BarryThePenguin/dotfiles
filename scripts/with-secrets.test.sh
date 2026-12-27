#!/usr/bin/env bash
# shellcheck disable=SC2016 # single-quoted snippets run inside sh -c on purpose
# Black-box tests for scripts/with-secrets. Hermetic: stubbed op and sops on a
# private PATH, fixture caches and an op map under a temp tree. No 1Password,
# no real caches, no network.
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ROOT="$TMP/root"
mkdir -p "$ROOT/dotfiles/scripts" "$ROOT/dotfiles/secrets" \
  "$ROOT/life/secrets" "$ROOT/work/secrets" "$TMP/bin" "$TMP/tmp"
cp "$here/with-secrets" "$ROOT/dotfiles/scripts/with-secrets"
chmod +x "$ROOT/dotfiles/scripts/with-secrets"
W="$ROOT/dotfiles/scripts/with-secrets"

cat >"$ROOT/dotfiles/scripts/op-map" <<'EOF'
TEST_ALPHA	op://Vault/Item Alpha/token
TEST_BETA	op://Vault/Item Beta/token
TEST_GAMMA	op://Vault/Item Gamma/password
LIFE_TOKEN	op://Vault/Life Token/password
WORK_TOKEN	op://Vault/Work Token/token
EMPTY_SECRET	op://Vault/Empty/token
EOF

cat >"$ROOT/dotfiles/secrets/dotfiles.env.sops" <<'EOF'
TEST_ALPHA=alpha-cache
TEST_BETA=beta-cache
UNRELATED_CACHE_SECRET=cache-leak
EOF
printf 'LIFE_TOKEN=life-cache\n' >"$ROOT/life/secrets/life.env.sops"
printf 'WORK_TOKEN=work-cache\n' >"$ROOT/work/secrets/work.env.sops"

cat >"$TMP/bin/op" <<'EOF'
#!/bin/sh
printf 'op %s\n' "$*" >> "$STUB_LOG"
[ "${OP_MODE:-ok}" = ok ] || { echo "op: locked" >&2; exit 1; }
case "$2" in
  "op://Vault/Item Alpha/token") printf 'alpha-live' ;;
  "op://Vault/Item Beta/token") printf 'beta-live' ;;
  "op://Vault/Item Gamma/password") printf 'gamma-live' ;;
  "op://Vault/Life Token/password") printf 'life-live' ;;
  "op://Vault/Work Token/token") printf 'work-live' ;;
  "op://Vault/Empty/token") ;;
  *) echo "op: item not found" >&2; exit 1 ;;
esac
EOF
cat >"$TMP/bin/sops" <<'EOF'
#!/bin/sh
printf 'sops %s\n' "$*" >> "$STUB_LOG"
[ "${SOPS_MODE:-ok}" = ok ] || { echo "sops: no key" >&2; exit 1; }
[ "$1" = -d ] || { echo "sops: unexpected args" >&2; exit 1; }
for last do :; done
cat "$last"
EOF
chmod +x "$TMP/bin/op" "$TMP/bin/sops"

fail=0
# run [VAR=val ...] -- <wrapper args> : the VAR=val pairs join the wrapper env.
run() {
  local envs=()
  while [ $# -gt 0 ] && [ "$1" != -- ]; do envs+=("$1"); shift; done
  shift
  : >"$TMP/log"
  rm -f "$TMP/ran"
  OUT="$(env -i PATH="$TMP/bin:/usr/bin:/bin" TMPDIR="$TMP/tmp" HOME="$TMP" \
    STUB_LOG="$TMP/log" RAN="$TMP/ran" ${envs[@]+"${envs[@]}"} \
    "$W" "$@" 2>"$TMP/err")"
  RC=$?
  ERR="$(cat "$TMP/err")"
}
t() { # t <name> <expected> <actual>
  if [ "$2" = "$3" ]; then
    printf '  ok    %s\n' "$1"
  else
    printf '  FAIL  %s: expected [%s] got [%s]\n' "$1" "$2" "$3"
    fail=1
  fi
}
bad() { printf '  FAIL  %s: %s\n' "$1" "$2"; fail=1; }
has() { # has <file> <needle> <name>
  if grep -qF -- "$2" "$1"; then printf '  ok    %s\n' "$3"; else
    printf '  FAIL  %s: missing [%s]\n' "$3" "$2"; fail=1; fi
}
lacks() { # lacks <file> <needle> <name>
  if grep -qF -- "$2" "$1"; then
    printf '  FAIL  %s: unexpected [%s]\n' "$3" "$2"; fail=1
  else printf '  ok    %s\n' "$3"; fi
}
err_has() { # err_has <needle> <name>
  if grep -qF -- "$1" <<<"$ERR"; then printf '  ok    %s\n' "$2"; else
    printf '  FAIL  %s: stderr missing [%s]: %s\n' "$2" "$1" "$ERR"; fail=1; fi
}
not_run() { # not_run <name>
  if [ -e "$TMP/ran" ]; then printf '  FAIL  %s: command ran\n' "$1"; fail=1
  else printf '  ok    %s\n' "$1"; fi
}
tmp_clean() { # tmp_clean <name>
  if [ -z "$(ls -A "$TMP/tmp")" ]; then printf '  ok    %s\n' "$1"; else
    printf '  FAIL  %s: %s left in TMPDIR\n' "$1" "$(ls -A "$TMP/tmp")"; fail=1; fi
}

# --- live reads: only named secrets, read from 1Password -------------------
run -- TEST_ALPHA TEST_BETA -- sh -c 'printf "%s|%s|%s" "${TEST_ALPHA-unset}" "${TEST_BETA-unset}" "${TEST_GAMMA-unset}"'
t "live read injects only named secrets" "alpha-live|beta-live|unset" "$OUT"
t "live read exits zero" 0 "$RC"
has "$TMP/log" "op read op://Vault/Item Alpha/token" "live read calls op"
lacks "$TMP/log" "op read op://Vault/Item Gamma" "live read skips unnamed secret"
lacks "$TMP/log" "sops " "live read does not decrypt a cache"

# --- locked/offline 1Password falls back to the committed cache ------------
run OP_MODE=locked -- TEST_ALPHA -- sh -c 'printf "%s|%s" "${TEST_ALPHA-unset}" "${UNRELATED_CACHE_SECRET-unset}"'
t "locked op falls back to cache" "alpha-cache|unset" "$OUT"
t "cached read exits zero" 0 "$RC"
has "$TMP/log" "sops -d" "cached read calls sops"

# --- explicit source selection ---------------------------------------------
run -- --cached TEST_BETA -- sh -c 'printf "%s" "${TEST_BETA-unset}"'
t "cached read filters to named secret" "beta-cache" "$OUT"
lacks "$TMP/log" "op " "--cached never calls op"

run OP_MODE=locked -- --live TEST_ALPHA -- sh -c 'touch "$RAN"'
t "--live fails without 1Password" 1 "$RC"
err_has "TEST_ALPHA" "--live error names secret"
not_run "--live does not run the command"

# --- loud failure when neither source resolves -----------------------------
run OP_MODE=locked -- TEST_GAMMA -- sh -c 'touch "$RAN"'
t "unresolved secret exits non-zero" 1 "$RC"
err_has "TEST_GAMMA" "error names missing secret"
not_run "unresolved secret does not run the command"

run -- NO_SUCH_SECRET -- sh -c 'touch "$RAN"'
t "unknown secret exits non-zero" 1 "$RC"
err_has "NO_SUCH_SECRET" "unknown secret named in error"
not_run "unknown secret does not run the command"

run -- EMPTY_SECRET -- sh -c 'touch "$RAN"'
t "empty live value exits non-zero" 1 "$RC"
err_has "EMPTY_SECRET" "empty live value named in error"
not_run "empty live value does not run the command"

run OP_MODE=locked SOPS_MODE=fail -- TEST_ALPHA -- sh -c 'touch "$RAN"'
t "undecryptable cache exits non-zero" 1 "$RC"
err_has "TEST_ALPHA" "undecryptable cache names secret"
not_run "undecryptable cache does not run the command"

# --- temporary materialisation: mode 600 under TMPDIR, cleaned on success --
run -- --cached --as-file TEST_ALPHA --as-file ALIAS=TEST_BETA TEST_ALPHA TEST_BETA -- sh -c '
  [ "$TEST_ALPHA" != "alpha-cache" ] || exit 11
  [ -f "$TEST_ALPHA" ] || exit 12
  [ "$(cat "$TEST_ALPHA")" = "alpha-cache" ] || exit 13
  [ "$(cat "$ALIAS")" = "beta-cache" ] || exit 14
  [ "$(stat -f %Lp "$TEST_ALPHA" 2>/dev/null || stat -c %a "$TEST_ALPHA")" = 600 ] || exit 15
  case "$TEST_ALPHA" in "$TMPDIR"/*) ;; *) exit 16 ;; esac
  printf "%s\n%s\n" "$TEST_ALPHA" "$ALIAS" > "${RAN%/*}/paths"'
t "as-file exposes a private temp path, not the value" 0 "$RC"
gone=1
while IFS= read -r p; do [ -e "$p" ] && gone=0; done <"$TMP/paths"
t "temp files removed after success" 1 "$gone"
tmp_clean "TMPDIR empty after success"

# --- cleanup on command failure, and exit status forwarding ----------------
run -- --cached --as-file TEST_ALPHA TEST_ALPHA -- sh -c 'printf "%s\n" "$TEST_ALPHA" > "${RAN%/*}/paths"; exit 7'
t "command exit status forwarded" 7 "$RC"
p="$(cat "$TMP/paths")"
if [ -e "$p" ]; then bad "temp file removed after failure" "$p remains"; else
  printf '  ok    %s\n' "temp file removed after failure"; fi
tmp_clean "TMPDIR empty after failure"

# --- profile separation: dotfiles-global vs life vs work -------------------
run OP_MODE=locked -- LIFE_TOKEN -- sh -c 'touch "$RAN"'
t "default (dotfiles) profile cannot see life cache" 1 "$RC"
err_has "LIFE_TOKEN" "life secret missing from dotfiles profile"
not_run "dotfiles profile failure does not run the command"

run OP_MODE=locked -- --profile life LIFE_TOKEN TEST_ALPHA -- sh -c 'printf "%s|%s" "${LIFE_TOKEN-unset}" "${TEST_ALPHA-unset}"'
t "life profile reads dotfiles and life caches" "life-cache|alpha-cache" "$OUT"

run OP_MODE=locked -- --profile life WORK_TOKEN -- sh -c 'touch "$RAN"'
t "life profile cannot see work cache" 1 "$RC"
not_run "life profile does not run the command"

run OP_MODE=locked -- --profile work WORK_TOKEN -- sh -c 'printf "%s" "${WORK_TOKEN-unset}"'
t "work profile reads work cache" "work-cache" "$OUT"

run OP_MODE=locked -- --profile work LIFE_TOKEN -- sh -c 'touch "$RAN"'
t "work profile cannot see life cache" 1 "$RC"
not_run "work profile does not run the command"

run OP_MODE=locked -- --cache "$ROOT/life/secrets/life.env.sops" LIFE_TOKEN -- sh -c 'printf "%s" "${LIFE_TOKEN-unset}"'
t "explicit --cache selects that cache" "life-cache" "$OUT"

run OP_MODE=locked -- --cache "$ROOT/life/secrets/life.env.sops" TEST_ALPHA -- sh -c 'true'
t "explicit --cache replaces the default cache" 1 "$RC"

run -- --profile nope TEST_ALPHA -- sh -c 'true'
t "unknown profile exits non-zero" 2 "$RC"
err_has "unknown profile" "unknown profile named in error"

if [ "$fail" = 0 ]; then echo "with-secrets test: PASS"; else echo "with-secrets test: FAIL"; fi
exit "$fail"
