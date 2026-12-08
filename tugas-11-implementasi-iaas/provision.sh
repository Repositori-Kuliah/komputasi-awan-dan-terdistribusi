#!/bin/bash
# Tugas 11 - Script Otomasi Perusahaan
#
# Pilih SATU skenario di bawah (atau buat versi kalian sendiri, jelaskan di README.md):
#   1. Backup otomatis terjadwal
#   2. Log rotation & cleanup
#   3. Health check periodik
#
# Skeleton ini memberi kerangka umum. Isi TODO sesuai skenario pilihan kelompok.

set -euo pipefail

LOG_FILE="/opt/provision/provision.log"

log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

log "Provisioning dimulai - simulasi VM baru menyala"

# TODO 1: implementasikan skenario otomasi yang kalian pilih di sini.
# Contoh skenario Backup:
#   SOURCE_DIR="/data/penting"
#   BACKUP_DIR="/data/backup"
#   mkdir -p "$SOURCE_DIR" "$BACKUP_DIR"
#   cp -r "$SOURCE_DIR"/* "$BACKUP_DIR/backup-$(date +%Y%m%d-%H%M%S)/" 2>/dev/null || true
#   log "Backup selesai ke $BACKUP_DIR"
#
# Contoh skenario Log Rotation:
#   LOG_DIR="/var/log/aplikasi"
#   find "$LOG_DIR" -type f -mtime +7 -exec rm {} \;
#   log "Log lebih dari 7 hari dibersihkan"
#
# Contoh skenario Health Check:
#   while true; do
#     if ! curl -sf http://localhost:8000/health > /dev/null; then
#       log "PERINGATAN: service tidak merespons!"
#     else
#       log "Service sehat"
#     fi
#     sleep 30
#   done

SOURCE_DIR="/data/penting"
BACKUP_DIR="/data/backup"
BACKUP_SCRIPT="/opt/provision/run_backup.sh"

mkdir -p "$SOURCE_DIR" "$BACKUP_DIR"

if [ ! -f "$SOURCE_DIR/transaksi_harian.csv" ]; then
    echo "id,tanggal,nominal" > "$SOURCE_DIR/transaksi_harian.csv"
    echo "1,2026-12-08,1500000" >> "$SOURCE_DIR/transaksi_harian.csv"
    echo "2,2026-12-08,2750000" >> "$SOURCE_DIR/transaksi_harian.csv"
fi
if [ ! -f "$SOURCE_DIR/konfigurasi_sistem.conf" ]; then
    echo "APP_ENV=production" > "$SOURCE_DIR/konfigurasi_sistem.conf"
    echo "DB_HOST=10.0.1.15" >> "$SOURCE_DIR/konfigurasi_sistem.conf"
fi
log "Data sumber disiapkan di $SOURCE_DIR"

cat << 'EOF' > "$BACKUP_SCRIPT"
#!/bin/bash
set -euo pipefail
SOURCE_DIR="/data/penting"
BACKUP_DIR="/data/backup"
LOG_FILE="/opt/provision/provision.log"
TIMESTAMP="$(date '+%Y%m%d-%H%M%S')"
TARGET="$BACKUP_DIR/backup-$TIMESTAMP"

mkdir -p "$TARGET"
rsync -a "$SOURCE_DIR/" "$TARGET/"
echo "$(date '+%Y-%m-%d %H:%M:%S') - [CRON] Backup otomatis berhasil ke $TARGET" >> "$LOG_FILE"
EOF
chmod +x "$BACKUP_SCRIPT"

"$BACKUP_SCRIPT"
log "Initial backup selesai dijalankan"

echo "* * * * * root $BACKUP_SCRIPT" > /etc/cron.d/company-backup
chmod 0644 /etc/cron.d/company-backup
service cron start
log "Daemon cron aktif: jadwal backup otomatis setiap 1 menit terdaftar di /etc/cron.d/company-backup"

log "Provisioning selesai"

# Jaga container tetap hidup agar bisa diamati (hapus baris ini jika skenario
# kalian memang dimaksudkan untuk exit setelah selesai, mis. one-shot backup).
tail -f /dev/null
