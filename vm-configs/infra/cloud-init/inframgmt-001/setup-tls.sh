#!/bin/bash
set -euo pipefail

set -a
. /etc/environment
set +a

chmod 0700 /etc/letsencrypt/secrets
systemctl daemon-reload

certbot certonly --non-interactive --agree-tos --keep-until-expiring \
  --email "gubler.florian@gmx.net" \
  --dns-cloudflare --dns-cloudflare-credentials /etc/letsencrypt/secrets/cloudflare.ini \
  --dns-cloudflare-propagation-seconds 60 -d ansible.local.floriangubler.ch \
  --deploy-hook /usr/local/sbin/semaphore-deploy-certificate

RENEWED_LINEAGE=/etc/letsencrypt/live/ansible.local.floriangubler.ch \
  /usr/local/sbin/semaphore-deploy-certificate
systemctl enable --now certbot.timer
