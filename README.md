# GP Split VPN untuk Linux (`project-v`)

Tool sederhana untuk menghubungkan server/PC Linux (**Ubuntu 22.04 / 24.04** atau **Debian 12+**, x86_64 & ARM64) ke VPN **GlobalProtect** dengan sistem **Split-Tunnel**.

**Kenapa pakai ini?**
- **Aman untuk SSH:** Koneksi internet biasa dan SSH ke server **tidak akan terputus**. Hanya IP yang Anda daftarkan saja yang dilewatkan ke VPN.
- **Praktis:** Tidak perlu buka browser untuk login SSO, otomatis menyimpan sesi login (~8 jam), dan bisa jalan otomatis 24/7.

---

## 1. Cara Install

Jalankan perintah berikut di terminal Linux Anda:

```bash
git clone https://github.com/zulfikar-jkt/project-v.git
cd project-v
sudo bash install.sh
```

> Tunggu hingga muncul tulisan **`INSTALASI SELESAI!`**. Installer akan otomatis menyiapkan semua kebutuhan yang diperlukan.

---

## 2. Isi Akun VPN (Portal, Email, Username, Password)

Jalankan perintah berikut lalu ikuti pertanyaan di layar:

```bash
sudo gp-split init
```

Isi data sesuai akun VPN Anda:
- **Portal URL:** alamat server VPN (contoh: `vpn.perusahaan.com`)
- **Gateway:** nama lokasi gateway (contoh: `Indonesia`, atau tekan Enter untuk otomatis)
- **Email:** email kantor / Microsoft SSO Anda
- **Username:** ID login Anda
- **Password:** password Anda *(saat diketik memang tidak muncul di layar, langsung tekan Enter)*

> Data login Anda disimpan **hanya di mesin Anda sendiri** di `/opt/gp-split-vpn/config.conf` dan dikunci agar hanya `root` yang bisa membaca.
>
> Jika suatu saat ingin mengubah password/akun, cukup jalankan ulang `sudo gp-split init` atau edit langsung file `/opt/gp-split-vpn/config.conf`.

---

## 3. Atur Daftar IP yang Lewat VPN (Whitelist)

Secara default, **belum ada IP** yang dilewatkan ke VPN. Anda harus mendaftarkan IP tujuan yang ingin diakses lewat VPN:

```bash
sudo nano /opt/gp-split-vpn/whitelist.conf
```

Tambahkan 1 IP (atau subnet) per baris. Tanda `#` dipakai untuk catatan opsional:

```text
10.0.1.10          # Server SSH kantor
198.51.100.10      # Aplikasi internal
10.20.0.0/16       # Satu jaringan subnet (opsional)
```

Simpan file (`Ctrl+O` → `Enter` → `Ctrl+X`).

> **Tips:** Kalau VPN sedang menyala dan Anda baru menambah/menghapus IP di `whitelist.conf`, jalankan perintah ini supaya langsung aktif **tanpa perlu mematikan VPN**:
> ```bash
> sudo gp-split reload
> ```

---

## 4. Tes Login & Jalankan VPN

**Langkah A — Tes apakah akun login sudah benar:**
```bash
sudo gp-split test-auth
```
Jika berhasil akan muncul **`TEST AUTH OK`**.

**Langkah B — Hidupkan VPN:**
```bash
sudo gp-split start
```

**Langkah C — Cek apakah VPN sudah menyala (Running):**
```bash
sudo gp-split status
```
Jika berhasil, bagian **Status** akan bertuliskan **`CONNECTED`** beserta IP VPN dan daftar IP whitelist yang aktif.

---

## 5. Perintah Sehari-hari

| Tujuan | Perintah |
|---|---|
| **Cek VPN nyala atau mati** | `sudo gp-split status` |
| **Hidupkan VPN** | `sudo gp-split start` |
| **Matikan VPN** | `sudo gp-split stop` |
| **Terapkan perubahan IP whitelist (tanpa putus)** | `sudo gp-split reload` |
| **Lihat log aktivitas (live)** | `sudo gp-split logs -f` *(tekan `Ctrl+C` untuk keluar)* |
| **Reset sesi login / paksa login ulang** | `sudo gp-split clear-cookie` |
| **Coba jalankan di layar (untuk cek error)** | `sudo gp-split connect` *(tekan `Ctrl+C` untuk stop)* |

---

## 6. (Opsional) Buat VPN Otomatis Nyala 24/7 & Saat Restart

Agar VPN otomatis menyala sendiri jika server restart atau koneksi sempat putus:

```bash
sudo gp-split stop
sudo gp-split install-service
sudo systemctl start gp-split-vpn
```

Untuk mencabut mode otomatis ini (tanpa uninstall):
```bash
sudo gp-split uninstall-service
```

---

## 7. Cara Hapus / Uninstall Bersih

Untuk mematikan VPN dan menghapus seluruh file & konfigurasi dari Linux Anda:

```bash
sudo bash /opt/gp-split-vpn/uninstall.sh
```
*(Opsional: jika ingin menghapus binary tambahan juga, jalankan `sudo rm -f /usr/local/bin/gpclient && sudo apt remove openconnect`.)*

---

## Troubleshooting Singkat

- **Sudah `CONNECTED` tapi IP tujuan belum bisa diakses?**
  Pastikan IP tujuan sudah ditulis di `/opt/gp-split-vpn/whitelist.conf` lalu jalankan `sudo gp-split reload`. Cek jalurnya dengan `ip route get <IP_TUJUAN>` — pastikan tertulis `dev tun0`.
- **Login gagal setelah ganti password?**
  Jalankan `sudo gp-split init` untuk memperbarui password, lalu `sudo gp-split clear-cookie`, kemudian `sudo gp-split start`.
- **Ingin cek detail error?**
  Jalankan `sudo gp-split logs`.
