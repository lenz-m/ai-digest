#!/bin/sh
# Entry point of the ai-digest container (see Dockerfile).
#
#   (no arguments)     dry run: preview only, nothing sent or committed
#   --apply            the real weekly run (what the server's timer passes)
#   smtp-test          send one short test email with the real settings
#   anything else      passed straight to `python -m pipeline.run`
set -eu

# First run on a fresh /state: seed the two hand-authored caches from the
# repo. After that the server's copies are the live ones (the run updates
# them), so a later edit to cache/fetch_strategy.json or cache/trust_tiers.json
# in the repo only reaches the server if its copy in
# /srv/ai-digest/state/cache/ is deleted (it is then re-seeded, and anything
# the run had learned since is re-detected).
mkdir -p /state/cache /state/outbox /state/preview
for f in fetch_strategy.json trust_tiers.json; do
    [ -e "/state/cache/$f" ] || cp "/app/cache/$f" "/state/cache/$f"
done

if [ "${1:-}" = smtp-test ]; then
    shift
    exec /app/.venv/bin/python -m deploy.smtp_test "$@"
fi
exec /app/.venv/bin/python -m pipeline.run "$@"
