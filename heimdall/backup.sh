#!/bin/bash
# Nightly (02:30, swf crontab): Forgejo is the canonical toonix repo, so copy it to the Seagate.
set -euo pipefail
mountpoint -q /media/seagate || { echo "$(date -Is) Seagate not mounted, skipping"; exit 1; }
DEST=/media/seagate/backups/forgejo
mkdir -p "$DEST/dumps"
# Consistent snapshot (SQLite DB + repos) via forgejo dump, keep 14 days
docker exec -u git forgejo forgejo dump -c /data/gitea/conf/app.ini --skip-log --tempdir /tmp --type tar.gz --file - \
  > "$DEST/dumps/forgejo-$(date +%F).tar.gz"
find "$DEST/dumps" -name 'forgejo-*.tar.gz' -mtime +14 -delete
# Plain file copy too (skips rebuildable caches and published ISOs)
rsync -a --delete --exclude cache/ --exclude isos/ /home/swf/forgejo-data/ "$DEST/data/"
echo "$(date -Is) ok"
