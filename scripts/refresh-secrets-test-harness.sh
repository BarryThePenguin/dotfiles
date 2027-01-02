# shellcheck shell=bash
# shellcheck disable=SC2034 # RC and fail are consumed by the sourcing test script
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

cat >"$ROOT/dotfiles/secrets/wakatime.cfg.sops" <<'EOF'
[settings]
api_key = wakatime-secret-value
EOF
printf 'placeholder\n' >"$ROOT/dotfiles/secrets/dotfiles.env.sops"
printf 'placeholder\n' >"$ROOT/life/secrets/life.env.sops"

cat >"$TMP/bin/secretspec" <<'EOF'
#!/bin/sh
printf 'secretspec %s\n' "$*" >> "$STUB_LOG"
[ "${SECRETSPEC_MODE:-ok}" = ok ] || { echo "secretspec: unavailable" >&2; exit 1; }
for last do :; done
if [ "${SECRETSPEC_FAIL_SECRET:-}" = "$last" ]; then echo "secretspec: failed" >&2; exit 1; fi
case "$last" in
  GITHUB_TOKEN) printf 'github-live-secret' ;;
  TODOIST_API_TOKEN)
    case "${TODOIST_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'todoist-live-secret' ;;
    esac ;;
  NOGON__APP__ACCESS_TOKEN) printf 'nogon-live-secret' ;;
  FORGEJO_NPM_TOKEN)
    case "${NPM_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'npm-live-read-token-9f3a' ;;
    esac ;;
  FORGEJO_TOKEN)
    case "${FORGEJO_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'forgejo-live-secret' ;;
    esac ;;
  WOODPECKER_CI_READER_TOKEN)
    case "${WOODPECKER_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'woodpecker-reader-live-token' ;;
    esac ;;
  OPENCODE_API_KEY)
    case "${OPENCODE_VALUE:-ok}" in
      empty) ;;
      newline) printf 'line1\nline2' ;;
      *) printf 'opencode-live-secret' ;;
    esac ;;
  OTEL_CF_ACCESS_CLIENT_ID) printf 'otel-id-live-secret' ;;
  OTEL_CF_ACCESS_CLIENT_SECRET) printf 'otel-secret-live-secret' ;;
  CLOUDFLARE_ACCOUNT_ID) printf 'cf-account-live-id' ;;
  CLOUDFLARE_HUB_TOKEN) printf 'cf-hub-live-secret' ;;
  *) echo "secretspec: secret not found" >&2; exit 1 ;;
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
chmod +x "$TMP/bin/secretspec" "$TMP/bin/sops"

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
  dol="$(find "$HOME/.config/doist" -mindepth 1 -name '.*' -print 2>/dev/null)"
  t "$1: no temp files in doist token dir" "" "$dol"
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
