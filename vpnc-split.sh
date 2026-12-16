#!/usr/bin/env bash
# vpnc-split.sh - Custom OpenConnect vpnc-script untuk split-tunnel IP whitelist.
# AMAN UNTUK SERVER SSH: tidak mengubah default route (0.0.0.0/0) maupun /etc/resolv.conf.

set -u

TUNDEV="${TUNDEV:-}"
REASON="${reason:-}"
VPN_IP="${INTERNAL_IP4_ADDRESS:-}"
VPN_MTU="${INTERNAL_IP4_MTU:-1350}"
# Batasi MTU maksimal 1350 agar aman dari PMTU blackhole (mis. VM cloud ber-MTU 9000)
if [ "$VPN_MTU" -gt 1350 ] 2>/dev/null; then
    VPN_MTU=1350
fi
WHITELIST_FILE="${GP_WHITELIST_FILE:-}"
STATE_FILE="${GP_STATE_FILE:-}"
GATEWAY_HOST="${GP_GATEWAY_HOST:-${VPNGATEWAY:-}}"
NLB_ROUTE=""
if [ -n "${CISCO_CSTP_OPTIONS:-}" ]; then
    nlb_cand="$(printf '%s' "$CISCO_CSTP_OPTIONS" | sed -n 's/.*split-include=\([0-9.]*\/32\).*/\1/p')"
    if [ -n "$nlb_cand" ]; then
        NLB_ROUTE="$nlb_cand"
    fi
fi

log_msg() {
    printf '[vpnc-split] %s\n' "$1" >&2
}

normalize_cidr() {
    local raw="$1"
    # Hapus komentar inline (# ...) dan catatan setelah spasi/tab
    raw="${raw%%#*}"
    raw="$(printf '%s' "$raw" | awk '{print $1}')"
    if [ -z "$raw" ]; then
        return 1
    fi
    # Validasi IPv4 atau IPv4/CIDR sederhana
    if printf '%s' "$raw" | grep -Eq '^[0-9]{1,3}(\.[0-9]{1,3}){3}(/[0-9]{1,2})?$'; then
        if printf '%s' "$raw" | grep -q '/'; then
            printf '%s\n' "$raw"
        else
            printf '%s/32\n' "$raw"
        fi
        return 0
    fi
    return 1
}

apply_whitelist_routes() {
    local count=0
    local applied_list=""

    if [ -z "$TUNDEV" ]; then
        log_msg "ERROR: TUNDEV kosong."
        return 1
    fi

    # Bersihkan route lama di interface VPN (tetap pertahankan IP lokal interface)
    ip route flush dev "$TUNDEV" 2>/dev/null || true

    # Pertahankan route /32 kontrol NLB gateway bila ada (bukan default route)
    if [ -n "$NLB_ROUTE" ]; then
        ip route replace "$NLB_ROUTE" dev "$TUNDEV" 2>/dev/null || true
    fi

    if [ -n "$WHITELIST_FILE" ] && [ -f "$WHITELIST_FILE" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            line="${line%$'\r'}"
            cidr="$(normalize_cidr "$line")" || continue
            if ip route replace "$cidr" dev "$TUNDEV" 2>/dev/null; then
                count=$((count + 1))
                if [ -z "$applied_list" ]; then
                    applied_list="$cidr"
                else
                    applied_list="${applied_list},${cidr}"
                fi
            else
                log_msg "Peringatan: gagal memasang route $cidr via $TUNDEV"
            fi
        done < "$WHITELIST_FILE"
    else
        log_msg "Peringatan: whitelist file tidak ditemukan ($WHITELIST_FILE); 0 route dipasang."
    fi

    if [ -n "$STATE_FILE" ]; then
        mkdir -p "$(dirname "$STATE_FILE")" 2>/dev/null || true
        {
            printf 'TUNDEV=%s\n' "$TUNDEV"
            printf 'VPN_IP=%s\n' "$VPN_IP"
            printf 'GATEWAY=%s\n' "$GATEWAY_HOST"
            printf 'ROUTE_COUNT=%s\n' "$count"
            printf 'ROUTES=%s\n' "$applied_list"
            printf 'NLB_ROUTE=%s\n' "$NLB_ROUTE"
            printf 'CONNECTED_AT=%s\n' "$(date +%s)"
        } > "$STATE_FILE"
        chmod 600 "$STATE_FILE" 2>/dev/null || true
    fi

    log_msg "Split-tunnel aktif di $TUNDEV (VPN IP: ${VPN_IP:-n/a}, ${count} route whitelist, default route & DNS tidak diubah)."
}

case "$REASON" in
    pre-init)
        exit 0
        ;;
    connect|reconnect)
        if [ -z "$TUNDEV" ] || [ -z "$VPN_IP" ]; then
            log_msg "ERROR: TUNDEV atau INTERNAL_IP4_ADDRESS tidak diberikan oleh openconnect."
            exit 1
        fi
        ip link set dev "$TUNDEV" up mtu "$VPN_MTU"
        ip addr replace "${VPN_IP}/32" dev "$TUNDEV"
        apply_whitelist_routes
        exit 0
        ;;
    attempt-reconnect)
        exit 0
        ;;
    disconnect)
        if [ -n "$TUNDEV" ]; then
            ip route flush dev "$TUNDEV" 2>/dev/null || true
            ip addr flush dev "$TUNDEV" 2>/dev/null || true
            ip link set dev "$TUNDEV" down 2>/dev/null || true
        fi
        if [ -n "$STATE_FILE" ] && [ -f "$STATE_FILE" ]; then
            rm -f "$STATE_FILE" 2>/dev/null || true
        fi
        log_msg "Interface ${TUNDEV:-tun} dibersihkan (disconnect)."
        exit 0
        ;;
    *)
        exit 0
        ;;
esac
