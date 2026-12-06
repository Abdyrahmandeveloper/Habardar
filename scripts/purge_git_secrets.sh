#!/usr/bin/env bash
# Rewrites git history to drop secrets that were committed by mistake.
#
# DESTRUCTIVE. Run it on a fresh clone, never on a working copy you still need,
# and tell every collaborator to re-clone afterwards. Requires git-filter-repo:
#   pip install git-filter-repo
#
# Usage (from the repository root):
#   ../scripts/purge_git_secrets.sh
set -euo pipefail

if ! command -v git-filter-repo >/dev/null 2>&1; then
  echo "git-filter-repo is required: pip install git-filter-repo" >&2
  exit 1
fi

if [ ! -d .git ]; then
  echo "Run this from the repository root." >&2
  exit 1
fi

git filter-repo \
  --invert-paths \
  --path 'railway' \
  --path 'railway/' \
  --path 'eval "$(ssh-agent -s)"' \
  --path 'eval "$(ssh-agent -s)".pub' \
  --path 'profil.html'

cat <<'MSG'

History rewritten. Next steps:
  1. git push --force-with-lease origin main
  2. Ask every collaborator to re-clone (old clones still contain the secrets).
  3. Revoke the SSH key and invalidate the railway.gov.tm session — rewriting
     history does not un-leak a credential.
  4. Check forks, mirrors and CI caches for the same files.
MSG
