#!/bin/bash
set -euo pipefail

: "${RENEWED_LINEAGE:?Certbot certificate lineage is required}"

install -d -o root -g semaphore -m 0750 /etc/semaphore/tls
install -o root -g semaphore -m 0640 "$RENEWED_LINEAGE/fullchain.pem" /etc/semaphore/tls/fullchain.pem
install -o root -g semaphore -m 0640 "$RENEWED_LINEAGE/privkey.pem" /etc/semaphore/tls/privkey.pem

if systemctl is-active --quiet semaphore.service; then
  systemctl restart semaphore.service
fi
