# ai-digest as a container, for the home server (Lenovo M710q, Debian 13).
# How it runs there (folders, schedule, alerts) lives in the homeserver repo:
# apps/ai-digest/compose.yaml and system/ai-digest/. Built by
#   sudo homeserver-deploy ai-digest
# from a clean checkout of main. THE TEST SUITE RUNS INSIDE THE BUILD: if a
# test fails, no image is made and the previous one stays in use.
#
# The container is a one-off job, not a service: the server's Monday timer
# starts it, it runs the pipeline once and exits. Default (no arguments) is a
# dry run, exactly like `python -m pipeline.run`; the timer passes --apply.
FROM python:3.13-slim-trixie

# tzdata: the vault note's date and the log file names use local time
# (TZ comes from compose). The `app` user (10001) must exist in /etc/passwd:
# reading-plan's first deploy showed some tools refuse a nameless uid.
RUN apt-get update \
 && apt-get install -y --no-install-recommends tzdata \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 10001 --user-group --no-create-home --home-dir /tmp --shell /usr/sbin/nologin app \
 && test "$(id -u app)" = 10001 \
 && pip install --no-cache-dir uv==0.12.13

WORKDIR /app
ENV UV_PROJECT_ENVIRONMENT=/app/.venv \
    UV_LINK_MODE=copy \
    UV_COMPILE_BYTECODE=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

# Dependencies first (cached between builds while uv.lock is unchanged),
# exactly as locked; dev group included so the tests can run.
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-install-project

COPY . .

# Tests gate the image (homeserver PLAN §8). Offline, fixtures and temporary
# folders only -- there is no real data in the build to touch anyway.
RUN .venv/bin/python -m pytest -q -p no:cacheprovider \
 && uv sync --frozen --no-dev --no-install-project \
 && mkdir -p /app/logs /state

# Where the run keeps everything it writes. /state is the server's
# /srv/ai-digest/state (in the vault); /app/logs is its logs/ subfolder.
# Everything else in the image is read-only. python-dotenv never overrides a
# variable that is already set, so these win over anything in .env.
ENV AI_DIGEST_SOURCES_TSV=/state/sources.tsv \
    AI_DIGEST_SOURCES_CACHE=/state/cache/sources_last_good.tsv \
    AI_DIGEST_SEEN_CACHE=/state/cache/seen.json \
    AI_DIGEST_FETCH_STRATEGY_CACHE=/state/cache/fetch_strategy.json \
    AI_DIGEST_TRUST_CACHE=/state/cache/trust_tiers.json \
    AI_DIGEST_SCORED_CACHE=/state/cache/last_run_scored.json \
    AI_DIGEST_OUTBOX=/state/outbox \
    AI_DIGEST_PREVIEW_DIR=/state/preview \
    HOME=/tmp

USER app
ENTRYPOINT ["/app/deploy/container-start.sh"]
