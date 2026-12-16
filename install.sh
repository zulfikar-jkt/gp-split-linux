#!/usr/bin/env bash
# install.sh - Pemasang semi-portable GP Split VPN di Ubuntu 22.04 / 24.04
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
    echo "ERROR: Jalankan dengan sudo: sudo bash install.sh" >&2
    exit 1
fi

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST_DIR="/opt/gp-split-vpn"

echo "[1/5] Memeriksa paket openconnect & library pendukung..."
if ! command -v openconnect >/dev/null 2>&1; then
    apt-get update -qq
    apt-get install -y openconnect
else
    echo "  openconnect sudah terinstal: $(command -v openconnect)"
fi

GPCLIENT_VER="3.7.1"
echo "[2/5] Memeriksa gpclient (yuezk/GlobalProtect-openconnect v${GPCLIENT_VER})..."
if ! command -v gpclient >/dev/null 2>&1; then
    ARCH="$(uname -m)"
    case "$ARCH" in
        x86_64|amd64) GP_ARCH="x86_64" ;;
        aarch64|arm64) GP_ARCH="aarch64" ;;
        *)
            echo "PERINGATAN: Arsitektur $ARCH belum punya binary gpclient prebuilt; akan memakai openconnect." >&2
            GP_ARCH=""
            ;;
    esac
    if [ -n "$GP_ARCH" ]; then
        TAR_URL="https://github.com/yuezk/GlobalProtect-openconnect/releases/download/v${GPCLIENT_VER}/globalprotect-openconnect_${GPCLIENT_VER}_${GP_ARCH}.bin.tar.xz"
        TMP_TAR="$(mktemp /tmp/gpclient-XXXXXX.tar.xz)"
        echo "  Mengunduh gpclient v${GPCLIENT_VER} (${GP_ARCH})..."
        if curl -fsSL "$TAR_URL" -o "$TMP_TAR"; then
            tar -xJf "$TMP_TAR" -C /usr/local/bin --strip-components=4 "globalprotect-openconnect_${GPCLIENT_VER}/artifacts/usr/bin/gpclient"
            chmod 755 /usr/local/bin/gpclient
            echo "  gpclient terinstal di /usr/local/bin/gpclient: $(/usr/local/bin/gpclient --version)"
        else
            echo "PERINGATAN: Gagal mengunduh gpclient dari GitHub; fallback ke openconnect." >&2
        fi
        rm -f "$TMP_TAR"
    fi
else
    echo "  gpclient sudah terinstal: $(command -v gpclient) ($(gpclient --version 2>/dev/null || true))"
fi

if [ ! -e /dev/net/tun ]; then
    echo "PERINGATAN: /dev/net/tun tidak ditemukan. Pastikan modul kernel 'tun' aktif." >&2
fi

echo "[3/5] Menyalin paket ke $DEST_DIR..."
mkdir -p "$DEST_DIR"
cp -f "$SRC_DIR/gp-split" "$DEST_DIR/gp-split"
cp -f "$SRC_DIR/vpnc-split.sh" "$DEST_DIR/vpnc-split.sh"
cp -f "$SRC_DIR/config.conf.example" "$DEST_DIR/config.conf.example"
cp -f "$SRC_DIR/uninstall.sh" "$DEST_DIR/uninstall.sh"
cp -f "$SRC_DIR/README.md" "$DEST_DIR/README.md"

if [ ! -f "$DEST_DIR/whitelist.conf" ]; then
    cp -f "$SRC_DIR/whitelist.conf" "$DEST_DIR/whitelist.conf"
else
    echo "  Mempertahankan $DEST_DIR/whitelist.conf yang sudah ada."
fi

chmod 755 "$DEST_DIR/gp-split" "$DEST_DIR/vpnc-split.sh" "$DEST_DIR/uninstall.sh"

echo "[4/5] Membuat symlink /usr/local/bin/gp-split..."
ln -sf "$DEST_DIR/gp-split" /usr/local/bin/gp-split

echo "[5/5] Verifikasi internal..."
/usr/bin/python3 "$DEST_DIR/gp-split" self-test

echo ""
echo "INSTALASI SELESAI!"
echo "Langkah berikutnya:"
echo "  1. Isi kredensial : sudo gp-split init"
echo "  2. Edit whitelist : sudo nano $DEST_DIR/whitelist.conf"
echo "  3. Tes login dulu : sudo gp-split test-auth"
echo "  4. Tes connect    : sudo gp-split connect   (Ctrl+C untuk stop)"
echo "  5. Jalankan 24/7  : sudo gp-split install-service && sudo systemctl start gp-split-vpn"
