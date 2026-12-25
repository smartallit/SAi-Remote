#!/bin/bash
# SAiDesk-Remote Support installer for Ubuntu 24.04 (native, no Docker)
#   sudo ./install.sh api      install/upgrade the web console + API on :21114
#   sudo ./install.sh hbbs     swap /usr/bin/hbbs for the build with ID blocking (backs up the original)
#   sudo ./install.sh firewall open 21114/tcp in ufw
#   sudo ./install.sh https    Caddy with an automatic certificate (needs ports 80/443)
#   sudo ./install.sh rollback-hbbs   put the original hbbs back
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DEST=/opt/saidesk-support
[ "$(id -u)" = 0 ] || { echo "run as root"; exit 1; }

case "${1:-}" in
api)
  mkdir -p "$DEST"/{bin,conf,resources,data,runtime}
  install -m 755 "$HERE/bin/apimain" "$DEST/bin/apimain"
  rm -rf "$DEST/resources/admin" "$DEST/resources/web" "$DEST/resources/i18n" "$DEST/resources/templates"
  cp -r "$HERE/resources/"* "$DEST/resources/"
  [ -f "$DEST/conf/config.yaml" ] || cp "$HERE/conf/config.yaml" "$DEST/conf/config.yaml"
  mkdir -p "$DEST/conf/admin"; cp -rn "$HERE/conf/admin/." "$DEST/conf/admin/" 2>/dev/null || true
  # replace the upstream welcome text; a customised one is left alone
  if grep -qs "RustDesk API" "$DEST/conf/admin/hello.html"; then cp "$HERE/conf/admin/hello.html" "$DEST/conf/admin/hello.html"; fi
  chmod 700 "$DEST/data"; chmod 600 "$DEST/conf/config.yaml"
  # only the local reverse proxy may set the client address
  sed -i 's/^\(\s*trust-proxy:\) ""/\1 "127.0.0.1"/' "$DEST/conf/config.yaml"
  install -m 644 "$HERE/saidesk-api.service" /etc/systemd/system/saidesk-api.service
  systemctl daemon-reload
  systemctl enable saidesk-api >/dev/null
  systemctl restart saidesk-api
  sleep 3
  systemctl --no-pager --lines=0 status saidesk-api || true
  echo; echo "Initial admin password (first install only):"
  grep -h "Admin Password Is" "$DEST/runtime/log.txt" 2>/dev/null | tail -1 || true
  journalctl -u saidesk-api --no-pager | grep "Admin Password Is" | tail -1 || true
  ;;
hbbs)
  ORIG=/usr/bin/hbbs.orig-$(dpkg-query -W -f='${Version}' rustdesk-server-hbbs 2>/dev/null || echo unknown)
  [ -f "$ORIG" ] || cp -p /usr/bin/hbbs "$ORIG"
  install -m 755 "$HERE/bin/hbbs" /usr/bin/hbbs.new
  mv /usr/bin/hbbs.new /usr/bin/hbbs
  apt-mark hold rustdesk-server-hbbs >/dev/null   # keep apt from overwriting the patched binary
  systemctl restart rustdesk-hbbs
  sleep 2
  systemctl --no-pager --lines=5 status rustdesk-hbbs || true
  printf 'idb' | timeout 2 nc -q1 127.0.0.1 21115 && echo "ID blocker: OK"
  echo "original kept at $ORIG"
  ;;
rollback-hbbs)
  ORIG=$(ls -1 /usr/bin/hbbs.orig-* | head -1)
  install -m 755 "$ORIG" /usr/bin/hbbs
  apt-mark unhold rustdesk-server-hbbs >/dev/null
  systemctl restart rustdesk-hbbs
  echo "restored $ORIG"
  ;;
https)
  # Needs TCP 80 and 443 forwarded here. For web remote over HTTPS, the router must also
  # forward external 21118 -> 31118 and 21119 -> 31119 on this host.
  DOMAIN="${2:-support.smartallit.com}"
  apt-get update -q && apt-get install -y -q caddy
  [ -f /etc/caddy/Caddyfile.orig ] || cp /etc/caddy/Caddyfile /etc/caddy/Caddyfile.orig
  cat > /etc/caddy/Caddyfile <<CADDY
$DOMAIN {
  reverse_proxy 127.0.0.1:21114
}
https://$DOMAIN:31118 {
  reverse_proxy 127.0.0.1:21118
}
https://$DOMAIN:31119 {
  reverse_proxy 127.0.0.1:21119
}
CADDY
  caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
  for p in 80 443 31118 31119; do ufw allow "$p/tcp" comment 'SAiDesk HTTPS'; done
  systemctl enable caddy >/dev/null; systemctl restart caddy
  sed -i "s#^\(\s*api-server:\) .*#\1 \"https://$DOMAIN\"#" "$DEST/conf/config.yaml"
  systemctl restart saidesk-api
  sleep 20
  curl -sS -o /dev/null -w 'https check: %{http_code}\n' --resolve "$DOMAIN:443:127.0.0.1" "https://$DOMAIN/_admin/" || \
    { echo "certificate not issued yet; check: journalctl -u caddy"; exit 2; }
  ;;
firewall)
  ufw allow 21114/tcp comment 'SAiDesk-Remote Support API/console'
  ;;
*)
  sed -n 2,8p "$0"; exit 1;;
esac
