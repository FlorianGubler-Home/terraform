#!/bin/bash
set -euo pipefail

export http_proxy=http://10.30.0.11:3128
export https_proxy="$http_proxy"
export HTTP_PROXY="$http_proxy"
export HTTPS_PROXY="$http_proxy"
export no_proxy=localhost,127.0.0.1,::1,10.30.0.0/24,.local.floriangubler.ch
export NO_PROXY="$no_proxy"

chmod 0700 /opt/authentik /etc/letsencrypt/secrets
install -d -o 1000 -g 1000 -m 0750 /opt/authentik/data /opt/authentik/custom-templates
systemctl daemon-reload
systemctl enable --now docker
systemctl restart docker

certbot certonly --non-interactive --agree-tos --keep-until-expiring \
  --email "gubler.florian@gmx.net" \
  --dns-cloudflare --dns-cloudflare-credentials /etc/letsencrypt/secrets/cloudflare.ini \
  --dns-cloudflare-propagation-seconds 60 -d authentik.local.floriangubler.ch

ln -sfn /etc/nginx/sites-available/authentik /etc/nginx/sites-enabled/authentik
rm -f /etc/nginx/sites-enabled/default
nginx -t
systemctl enable --now nginx certbot.timer
systemctl reload nginx

cd /opt/authentik
docker compose up -d --remove-orphans
