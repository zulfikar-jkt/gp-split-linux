#!/usr/bin/env bash
# uninstall.sh - Rollback & hapus bersih GP Split VPN dari server Linux
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: Jalankan dengan sudo: sudo bash uninstall.sh" >&2
    exit 1
fi

DEST_DIR="/opt/gp-split-vpn"

echo "[1/3] Menghentikan VPN dan mencabut systemd service..."
if [ -x "$DEST_DIR/gp-split" ]; then
    "$DEST_DIR/gp-split" stop || true
    "$DEST_DIR/gp-split" uninstall-service || true
else
    systemctl stop gp-split-vpn 2>/dev/null || true
    systemctl disable gp-split-vpn 2>/dev/null || true
    rm -f /etc/systemd/system/gp-split-vpn.service
    systemctl daemon-reload 2>/dev/null || true
fi

echo "[2/3] Menghapus symlink /usr/local/bin/gp-split..."
rm -f /usr/local/bin/gp-split

echo "[3/3] Menghapus direktori $DEST_DIR..."
rm -rf "$DEST_DIR"

echo "Uninstall selesai. Paket apt 'openconnect' tetap utuh (hapus opsional via: sudo apt remove openconnect)."
