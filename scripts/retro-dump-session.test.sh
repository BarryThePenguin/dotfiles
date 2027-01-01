#!/usr/bin/env bash
# Hermetic regression test for scripts/retro-dump-session.
#
# Guards the 2027-01-01 bug: OpenCode's session API now returns user messages
# with `text` (plus attached skills/files) rather than `content`, so the dump
# emitted blank USER lines and a retro could not see the prompts. The API is
# shimmed with fixtures; no live OpenCode, cluster or network is needed.
set -uo pipefail

script="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/retro-dump-session"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat >"$tmp/sessions.json" <<'EOF'
{"data":[{"id":"ses_fixture","title":"Fixture session","location":{"directory":"/work"},"time":{"created":1700000000000,"updated":1700000002000}}]}
EOF

cat >"$tmp/messages.json" <<'EOF'
{
  "data": [
    {"id":"m3","type":"assistant","time":{"created":3000},"content":[
      {"type":"text","text":"I will check."},
      {"type":"tool","name":"shell","state":{"status":"completed","input":{"command":"ls"},"content":[{"type":"text","text":"ok"}],"metadata":{"exit":0}}}
    ]},
    {"id":"m2","type":"user","time":{"created":2000},"content":[{"type":"text","text":"legacy prompt"}]},
    {"id":"m1","type":"user","time":{"created":1000},"text":"@retro check this","skills":[{"id":"retro","name":"retro"}],"files":[{"name":"notes.md"}]}
  ]
}
EOF

cat >"$tmp/opencode" <<'EOF'
#!/usr/bin/env bash
case "$3" in
  /api/session) cat "$FIXTURE_SESSIONS" ;;
  /api/session/ses_fixture/message*) cat "$FIXTURE_MESSAGES" ;;
  *) echo "unexpected api path: $3" >&2; exit 1 ;;
esac
EOF
chmod +x "$tmp/opencode"

out="$(FIXTURE_SESSIONS="$tmp/sessions.json" FIXTURE_MESSAGES="$tmp/messages.json" \
  PATH="$tmp:$PATH" "$script" ses_fixture 2>&1)"
status=$?

fail=0
if [ "$status" -ne 0 ]; then
  printf '  FAIL  exit status %s: %s\n' "$status" "$out"
  fail=1
fi
for needle in \
  '[msg 1] USER: @retro check this [skills: retro] [files: notes.md]' \
  '[msg 2] USER: legacy prompt' \
  '[msg 3] agent: I will check.' \
  'tool calls: 1 completed, 0 failed'; do
  if grep -qF -- "$needle" <<<"$out"; then
    printf '  ok    %s\n' "$needle"
  else
    printf '  FAIL  missing: %s\n' "$needle"
    fail=1
  fi
done
if [ "$fail" -ne 0 ]; then
  printf '%s\n' "$out" | sed 's/^/        | /'
  echo "retro-dump-session test: FAIL"
else
  echo "retro-dump-session test: PASS"
fi
exit "$fail"
