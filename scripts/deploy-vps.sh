#!/usr/bin/env bash
set -euo pipefail

sha="${1:?Commit SHA required}"
[[ "$sha" =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid commit SHA" >&2; exit 1; }
live=/www/wwwroot/evercraft
test -f "$live/.env"
test -d "$live/dist"
command -v node >/dev/null
command -v npm >/dev/null
command -v rsync >/dev/null
command -v git >/dev/null

stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT
git clone --quiet https://github.com/aweshtarikkhan/evercraft.git "$stage/app"
cd "$stage/app"
git checkout --quiet --detach "$sha"
cp "$live/.env" .env
chmod 600 .env
export npm_config_cache="$HOME/.npm-cache"
export PUPPETEER_CACHE_DIR="$HOME/.cache/puppeteer"
# The repository tracks generated output. Build into a clean directory.
mv dist "$stage/previous-repo-dist"
npm ci
npm run build
test -s dist/index.html

backup="$HOME/evercraft-deploy-backups/$(date -u +%Y%m%dT%H%M%SZ)-$sha"
mkdir -p "$backup"
sync_options=(-rt --no-perms --exclude=/.user.ini --exclude=/.well-known/)
rsync "${sync_options[@]}" "$live/dist/" "$backup/"
if ! rsync "${sync_options[@]}" --delete dist/ "$live/dist/"; then
  echo "Deployment failed; restoring frontend backup" >&2
  rsync "${sync_options[@]}" --delete "$backup/" "$live/dist/"
  exit 1
fi
echo "Frontend deployed at $sha. Backup: $backup"
