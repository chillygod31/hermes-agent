#!/usr/bin/env bash
# Deploy local hermes-agent changes to Mac 2 (always-on runtime) and restart.
# Usage: ./deploy-mac2.sh [--no-restart]
#
# Mac 2 SSH: chil@192.168.178.171
# Remote path: /Users/chil/Projects/hermes-agent
# Runtime: PM2 process named "hermes" running `.venv/bin/python3 gateway/run.py`

set -euo pipefail

REMOTE_HOST="chil@192.168.178.171"
REMOTE_PATH="/Users/chil/Projects/hermes-agent"
LOCAL_DIR="$(cd "$(dirname "$0")" && pwd)"

RESTART=1
if [[ "${1:-}" == "--no-restart" ]]; then
    RESTART=0
fi

echo "→ Syncing $LOCAL_DIR → $REMOTE_HOST:$REMOTE_PATH"
# --delete is omitted on purpose: Hermes on Mac 2 has a populated .venv and
# runtime state we don't want to wipe. Only propagate added/changed files.
rsync -avz \
    --exclude '.venv/' \
    --exclude 'node_modules/' \
    --exclude '__pycache__/' \
    --exclude '*.pyc' \
    --exclude '.git/' \
    --exclude '.DS_Store' \
    --exclude 'landingpage/node_modules/' \
    --exclude 'website/node_modules/' \
    --exclude 'logs/' \
    --exclude '*.log' \
    --exclude '.env' \
    -e ssh \
    "$LOCAL_DIR/" "$REMOTE_HOST:$REMOTE_PATH/"

echo "→ Installing any new Python dependencies into .venv on Mac 2"
ssh "$REMOTE_HOST" "cd $REMOTE_PATH && .venv/bin/pip install -q -r requirements.txt 2>&1 | tail -5"

if [[ $RESTART -eq 1 ]]; then
    echo "→ Restarting hermes via PM2"
    ssh "$REMOTE_HOST" "export PATH=/usr/local/bin:\$PATH && pm2 restart hermes"
    sleep 4
    ssh "$REMOTE_HOST" "export PATH=/usr/local/bin:\$PATH && pm2 logs hermes --lines 8 --nostream"
    echo "→ Done. Tail logs: ssh $REMOTE_HOST 'export PATH=/usr/local/bin:\$PATH && pm2 logs hermes'"
else
    echo "→ Skipped restart. Files synced; hermes still running old code."
fi
