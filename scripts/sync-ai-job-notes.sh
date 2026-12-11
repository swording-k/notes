#!/usr/bin/env bash
set -euo pipefail

SRC="/Users/baojian/Library/Mobile Documents/iCloud~md~obsidian/Documents/AI-jod-notes/"
REPO_ROOT="/Users/baojian/Desktop/notes"
DEST="${REPO_ROOT}/notes/ai-job-notes/"

MODE="dry-run"
for arg in "$@"; do
  case "$arg" in
    --dry-run) MODE="dry-run" ;;
    --apply) MODE="apply" ;;
    --push) MODE="push" ;;
    *)
      echo "Usage: $0 [--dry-run | --apply | --push]" >&2
      exit 1
      ;;
  esac
done

if [[ ! -d "$SRC" ]]; then
  echo "ERROR: Source directory not found: $SRC" >&2
  exit 1
fi

mkdir -p "$DEST"

RSYNC_ARGS=(
  -av
  --delete
  --delete-excluded
  --exclude='/03-实习经历/'
  --exclude='/05-实习经历/'
  --exclude='/.git/'
  --exclude='**/.git/'
  --exclude='/.obsidian/'
  --exclude='/.claude/'
  --exclude='/.claudian/'
  --exclude='/.workbuddy/'
  --exclude='.DS_Store'
  --exclude='/同步测试.txt'
  --exclude='/已迁移到iCloud.md'
  --exclude='*.textClipping'
)

if [[ "$MODE" == "dry-run" ]]; then
  RSYNC_ARGS+=(--dry-run --itemize-changes)
  echo "[DRY-RUN] Previewing sync: $SRC -> $DEST"
  rsync "${RSYNC_ARGS[@]}" "$SRC" "$DEST"
  exit 0
fi

echo "[SYNC] Syncing $SRC -> $DEST"
rsync "${RSYNC_ARGS[@]}" "$SRC" "$DEST"

# Safety guard: ensure excluded internship folders never exist in destination
if [[ -e "${DEST}03-实习经历" || -e "${DEST}05-实习经历" ]]; then
  echo "ERROR: Excluded internship directory still present in $DEST" >&2
  exit 1
fi

if [[ "$MODE" == "apply" ]]; then
  echo "[APPLY] Sync complete (not committed or pushed)."
  git -C "$REPO_ROOT" status --short -- notes/ai-job-notes scripts/sync-ai-job-notes.sh | sed -n '1,40p'
  exit 0
fi

# --push mode: refuse if unrelated staged changes exist, then stage & commit only ai-job-notes + script
UNRELATED_STAGED="$(git -C "$REPO_ROOT" diff --cached --name-only -- ':!notes/ai-job-notes' ':!scripts/sync-ai-job-notes.sh')"
if [[ -n "$UNRELATED_STAGED" ]]; then
  echo "ERROR: Unrelated files are already staged in $REPO_ROOT; refusing to mix them into sync commit:" >&2
  echo "$UNRELATED_STAGED" >&2
  exit 1
fi

git -C "$REPO_ROOT" add -A -- notes/ai-job-notes scripts/sync-ai-job-notes.sh

if git -C "$REPO_ROOT" diff --cached --name-only | grep -qE '(^|/)(03-实习经历|05-实习经历)/'; then
  echo "ERROR: Staged files include excluded internship directory. Aborting." >&2
  exit 1
fi

if git -C "$REPO_ROOT" diff --cached --quiet -- notes/ai-job-notes scripts/sync-ai-job-notes.sh; then
  echo "[PUSH] No changes in notes/ai-job-notes to commit."
  exit 0
fi

TS="$(date '+%Y-%m-%d %H:%M')"
git -C "$REPO_ROOT" commit --only -m "sync(ai-job-notes): sync from iCloud (${TS})" -- notes/ai-job-notes scripts/sync-ai-job-notes.sh
git -C "$REPO_ROOT" push origin main
echo "[PUSH] Committed and pushed to origin/main."
