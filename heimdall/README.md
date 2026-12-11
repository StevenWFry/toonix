# heimdall: self-hosted Toonix forge and ISO builds

Forgejo (canonical repo, push-mirrors to GitHub) + a privileged KVM runner + an ISO web folder.
Deployed from `~/forgejo` (a symlink to this folder). Data: `/home/swf/forgejo-data/` on the internal SSD.

| Piece | Where | Reach it at |
|---|---|---|
| Forgejo 17.0.3 | container `forgejo`, 127.0.0.1:3000, SSH 2222 (LAN) | http://forgejo.heimdall.lan, `ssh://git@forgejo.heimdall.lan:2222/swf/toonix.git` |
| Runner 13.3.0 | container `forgejo-runner`, label `heimdall-kvm`, scope swf/toonix only | Forgejo > toonix > Settings > Actions > Runners |
| ISO files | container `forgejo-isos` (read-only), 127.0.0.1:8099 | http://isos.heimdall.lan |
| Job image | `toonix-builder:45` (runner-image/Dockerfile) | |
| Caches | `forgejo-data/cache/dnf`, `cache/netinst` | |
| Backup | `backup.sh`, swf crontab 02:30 | `/media/seagate/backups/forgejo/` |

## Security model
Build jobs run **privileged with host /dev**: anything a toonix workflow does runs as root on heimdall.
- Runner registered to `swf/toonix` only, unique label `heimdall-kvm`, capacity 1, 9 GiB RAM cap per job.
- Open registration off; new repos are created without the Actions unit.
- Never enable Actions on another repo for this runner, and never run workflows from forks/PRs by others.

## Host changes (root, done once)
- `/etc/caddy/Caddyfile`: sites `http://forgejo.heimdall.lan` -> localhost:3000 and `http://isos.heimdall.lan` -> localhost:8099, then `sudo systemctl reload caddy`.
- Pi-hole Local DNS: `forgejo.heimdall.lan` and `isos.heimdall.lan` -> 192.168.2.8.

## Common tasks
- Rebuild the job image (new Fedora packages): `docker build -t toonix-builder:45 ~/forgejo/runner-image`
- Update Forgejo/runner: change the tag in docker-compose.yml, `cd ~/forgejo && docker compose pull && docker compose up -d`
- Run a build now: Forgejo > toonix > Actions > Build ISO > Run workflow

## Rollback (each piece independently)
- **Runner:** `cd ~/forgejo && docker compose stop runner && docker compose rm -f runner`; delete it under toonix > Settings > Actions > Runners. Remove `forgejo-data/runner/`.
- **ISO site:** `docker compose rm -sf isos`; remove the `isos.heimdall.lan` Caddy block and DNS record; `sudo systemctl reload caddy`.
- **Push mirror:** toonix > Settings > Repository > Mirror settings > delete; revoke the GitHub token on github.com. Re-enable the `push: tags` trigger in `.github/workflows/build-iso.yml`. Then push to GitHub directly again.
- **Everything:** `cd ~/forgejo && docker compose down`, remove both Caddy blocks and DNS records, reload Caddy, remove the crontab line, `rm -rf ~/forgejo-data` (needs sudo for root-owned cache files) and the `~/forgejo` symlink. GitHub is untouched by all of this except the mirror pushes.
