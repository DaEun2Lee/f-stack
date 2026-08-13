#!/usr/bin/env bash

set -euo pipefail

# ============================================================
# apply_hatcp.sh
#
# Apply HA/TCP modifications from:
#   https://github.com/DaEun2Lee/f-stack.git
#   branch: integrated
#
# to an existing F-Stack repository.
#
# Usage:
#   ./apply_hatcp.sh /data/f-stack
#
# Example:
#   ./apply_hatcp.sh ~/f-stack
# ============================================================

TARGET_DIR="${1:-}"

HATCP_REMOTE="hatcp-integrated"
HATCP_REPO="https://github.com/DaEun2Lee/f-stack.git"
HATCP_BRANCH="integrated"

# ------------------------------------------------------------
# 1. Check arguments
# ------------------------------------------------------------

if [ -z "$TARGET_DIR" ]; then
    echo "Usage:"
    echo "  $0 <F-Stack directory>"
    echo
    echo "Example:"
    echo "  $0 /data/f-stack"
    exit 1
fi

if [ ! -d "$TARGET_DIR" ]; then
    echo "[ERROR] Directory does not exist:"
    echo "        $TARGET_DIR"
    exit 1
fi

if [ ! -d "$TARGET_DIR/.git" ]; then
    echo "[ERROR] Target is not a Git repository:"
    echo "        $TARGET_DIR"
    exit 1
fi

cd "$TARGET_DIR"

echo
echo "============================================================"
echo " HA/TCP -> F-Stack integration"
echo "============================================================"
echo "Target directory : $TARGET_DIR"
echo "Source repository: $HATCP_REPO"
echo "Source branch    : $HATCP_BRANCH"
echo "============================================================"
echo

# ------------------------------------------------------------
# 2. Make sure local F-Stack is clean
# ------------------------------------------------------------

if [ -n "$(git status --porcelain)" ]; then
    echo "[ERROR] F-Stack working tree contains local changes."
    echo
    git status --short
    echo
    echo "Please commit or stash them before applying HA/TCP."
    exit 1
fi

echo "[1/7] Working tree is clean."

# ------------------------------------------------------------
# 3. Register HA/TCP-modified F-Stack repository
# ------------------------------------------------------------

if git remote get-url "$HATCP_REMOTE" >/dev/null 2>&1; then
    git remote set-url "$HATCP_REMOTE" "$HATCP_REPO"
else
    git remote add "$HATCP_REMOTE" "$HATCP_REPO"
fi

echo "[2/7] HA/TCP remote configured."

# ------------------------------------------------------------
# 4. Fetch integrated branch
# ------------------------------------------------------------

git fetch "$HATCP_REMOTE" "$HATCP_BRANCH"

SOURCE_REF="$HATCP_REMOTE/$HATCP_BRANCH"

echo "[3/7] integrated branch fetched."

# ------------------------------------------------------------
# 5. Find common ancestor
# ------------------------------------------------------------

BASE_COMMIT="$(git merge-base HEAD "$SOURCE_REF" || true)"

if [ -z "$BASE_COMMIT" ]; then
    echo "[ERROR] Cannot find a common Git ancestor."
    echo
    echo "The installed F-Stack may be based on a different version."
    exit 1
fi

echo
echo "Common base commit:"
echo "  $BASE_COMMIT"
echo

# ------------------------------------------------------------
# 6. Generate patch
#
# config.ini is intentionally NOT included.
# It contains server-specific configuration.
# ------------------------------------------------------------

PATCH_FILE="$(mktemp /tmp/hatcp-fstack-XXXXXX.patch)"

cleanup()
{
    rm -f "$PATCH_FILE"
}

trap cleanup EXIT

echo "[4/7] Generating HA/TCP patch..."

git diff --binary \
    "$BASE_COMMIT" \
    "$SOURCE_REF" \
    -- \
    freebsd \
    lib/Makefile \
    example/wan_acc \
    > "$PATCH_FILE"

if [ ! -s "$PATCH_FILE" ]; then
    echo
    echo "[ERROR] Generated patch is empty."
    echo "There may be no differences to apply."
    exit 1
fi

echo
echo "Patch size:"
du -h "$PATCH_FILE"
echo

# ------------------------------------------------------------
# 7. Check patch before touching files
# ------------------------------------------------------------

echo "[5/7] Checking whether patch can be applied..."

if ! git apply --check "$PATCH_FILE"; then
    echo
    echo "============================================================"
    echo "[ERROR] Patch cannot be applied cleanly."
    echo "============================================================"
    echo
    echo "Possible reason:"
    echo "  The target F-Stack version differs from the version"
    echo "  used while developing the HA/TCP integration."
    echo
    echo "Current target commit:"
    git log -1 --oneline
    echo
    echo "Integrated common base:"
    echo "  $BASE_COMMIT"
    echo
    exit 1
fi

echo "[6/7] Patch check succeeded."

# ------------------------------------------------------------
# 8. Apply patch
# ------------------------------------------------------------

git apply "$PATCH_FILE"

echo "[7/7] HA/TCP patch applied."

echo
echo "============================================================"
echo " HA/TCP integration completed"
echo "============================================================"
echo

echo "Modified files:"
git status --short

echo
echo "IMPORTANT:"
echo
echo "config.ini was NOT overwritten."
echo
echo "Configure it separately for the server:"
echo
echo "  Server 1 example:"
echo "    cp config.server1.ini config.ini"
echo
echo "  Server 2 example:"
echo "    cp config.server2.ini config.ini"
echo
echo "Then build F-Stack and WAN Accelerator."
echo
