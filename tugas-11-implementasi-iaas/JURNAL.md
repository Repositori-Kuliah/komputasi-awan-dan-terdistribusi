# Jurnal Proses — Tugas 11

## Pemilihan skenario otomasi
- Skenario dipilih & alasan:
  Kami memilih skenario **Backup Otomatis Terjadwal (`cron` + `rsync`)**.
  - **Alasan pemilihan:** Pada operasional perusahaan (seperti FoodGo), pencadangan berkala terhadap file transaksi dan konfigurasi produksi merupakan kebutuhan vital untuk mencegah kehilangan data (*data loss*). Penggunaan `rsync` jauh lebih efisien dibanding `cp` biasa karena mendukung sinkronisasi berbasis delta (*incremental*), menjaga atribut/permission file (`-a`), dan siap dikembangkan untuk backup lintas server via SSH. Penjadwalan dengan `cron` mensimulasikan layanan daemon latar belakang yang umum berjalan pada server Linux kustom.

- Penjelasan fungsi tiap bagian `provision.sh` & eksperimen penghapusan baris:
  1. `set -euo pipefail`: Mengaktifkan mode *strict* Bash agar skrip langsung berhenti jika terjadi error perintah (`-e`), pemakaian variabel yang belum didefinisikan (`-u`), atau kegagalan pada *pipeline* (`-o pipefail`).
  2. Fungsi `log()` & `LOG_FILE="/opt/provision/provision.log"`: Mencatat setiap tahapan provisioning beserta *timestamp* ke layar (`stdout`) sekaligus menyimpannya ke file log menggunakan `tee -a`.
  3. Penyiapan direktori dan data dummy (`/data/penting` dan `/data/backup`): Membuat folder sumber & tujuan serta file simulasi perusahaan (`transaksi_harian.csv` dan `konfigurasi_sistem.conf`).
  4. Pembuatan `/opt/provision/run_backup.sh` dan `chmod +x`: Menghasilkan skrip eksekutor backup berbasis `rsync -a` dengan penamaan folder berbasis timestamp (`backup-YYYYMMDD-HHMMSS`) lalu memberinya izin eksekusi.
  5. Eksekusi awal (`"$BACKUP_SCRIPT"`): Menjalankan *initial backup* segera saat container/"VM" pertama kali menyala (meniru *user-data script* pada AWS EC2).
  6. Registrasi cron job (`/etc/cron.d/company-backup` dengan `chmod 0644`) & `service cron start`: Mendaftarkan jadwal eksekusi setiap 1 menit (`* * * * *`) untuk keperluan simulasi dan menyalakan daemon `cron`.
  7. `tail -f /dev/null`: Menjaga proses utama (*PID 1*) tetap aktif di foreground agar container tidak langsung mati setelah provisioning selesai, sehingga daemon `cron` tetap bisa berjalan di latar belakang.
  - **Hasil Eksperimen Penghapusan Baris (diuji langsung pada container `foodgo-custom-vm`):**
    1. **Menghapus baris `tail -f /dev/null`:** Skrip selesai dieksekusi dengan *exit code* `0` tepat setelah log `"Provisioning selesai"`, tetapi **container langsung berhenti/mati (`Exited (0)`)**. Akibatnya, daemon `cron` di latar belakang ikut terhenti dan backup terjadwal tidak pernah tereksekusi pada menit-menit berikutnya.
    2. **Menghapus baris `chmod +x "$BACKUP_SCRIPT"`:** Eksekusi langsung gagal pada pemanggilan `"$BACKUP_SCRIPT"` dengan pesan error `bash: line 75: /opt/provision/run_backup.sh: Permission denied` (*exit code* `126`). Karena `set -euo pipefail` aktif, seluruh proses provisioning langsung terhenti sebelum mencapai `service cron start`.

- Analisis Mengapa Skenario Ini Termasuk IaaS (Bukan PaaS/SaaS):
  - Pada model **IaaS (Infrastructure as a Service)**, penyedia cloud hanya bertanggung jawab atas perangkat keras fisik, jaringan dasar, penyimpanan fisik, dan lapisan virtualisasi (*hypervisor*).
  - **Pengguna (perusahaan)** memegang kendali penuh mulai dari **Sistem Operasi (Ubuntu 22.04)**, manajemen paket sistem (`apt-get install cron rsync`), konfigurasi daemon OS (`/etc/cron.d/`), struktur filesystem (`/data/penting`, `/data/backup`), hingga penulisan dan eksekusi skrip otomasi (`provision.sh`).
  - Pada **PaaS**, pengguna tidak mengelola OS, daemon `cron` sistem, maupun instalasi paket `apt` (hanya men-deploy kode aplikasi). Pada **SaaS**, pengguna hanya memakai perangkat lunak siap pakai tanpa mengelola infrastruktur maupun skrip sistem.

- Analisis Perbedaan Docker Container vs VM Sungguhan & Keterbatasan Simulasi:
  - **Isolasi Kernel:** VM sungguhan (melalui *hypervisor* seperti KVM, Xen, atau AWS Nitro) menjalankan **kernel OS sendiri yang terisolasi penuh** di atas perangkat keras virtual. Sebaliknya, Docker container **berbagi kernel yang sama dengan host** dan hanya mengisolasi proses menggunakan fitur Linux *namespaces* dan *cgroups*. Hal ini terbukti langsung saat kami menjalankan `uname -r` di dalam container `ubuntu:22.04` yang menghasilkan `6.18.58.1-microsoft-standard-WSL2` (kernel host WSL2, bukan kernel bawaan Ubuntu).
  - **Overhead & Boot Time:** Container memiliki *overhead* memori/CPU sangat kecil dan menyala dalam hitungan detik karena tidak perlu melakukan *booting* OS/kernel penuh, sedangkan VM membutuhkan waktu *boot* lebih lama dan alokasi RAM tetap untuk setiap *guest OS*.
  - **Use Case:** Container cocok untuk *microservices*, CI/CD, dan aplikasi *stateless* berdensitas tinggi. VM sungguhan lebih cocok untuk isolasi keamanan *multi-tenant* ketat, beban kerja *legacy*, atau kebutuhan kontrol level kernel.
  - **Kapan simulasi Docker tidak cukup merepresentasikan IaaS asli:** (1) Jika perusahaan membutuhkan **modifikasi kernel Linux custom** (mis. memuat modul kernel khusus/eBPF tertentu atau *tuning* `sysctl` level host), (2) Jika perusahaan membutuhkan **OS yang berbeda total dari host** (mis. menjalankan Windows Server atau FreeBSD di atas host Linux), atau (3) Jika dibutuhkan isolasi keamanan setingkat *hardware hypervisor* untuk kepatuhan regulasi yang melarang *shared kernel*.

- Estimasi Kasar Biaya Deploy ke VM Cloud Sungguhan (AWS EC2):
  - Untuk skrip otomasi ringan (`cron` + `rsync`) dengan beban CPU dan memori rendah, spesifikasi minimal yang dibutuhkan adalah **1 vCPU, 1 GB RAM, dan 8–20 GB SSD (EBS gp3)** — setara instance **AWS EC2 `t2.micro`** atau **`t3.micro`** (Region Asia Pacific Jakarta `ap-southeast-3` atau Singapore `ap-southeast-1`).
  - **Dalam Free Tier (12 bulan pertama):** Gratis hingga 750 jam/bulan (cukup untuk 1 instance menyala 24/7) beserta 30 GB EBS storage.
  - **Estimasi biaya setelah keluar dari Free Tier (On-Demand, ~730 jam/bulan):**
    - Komputasi `t3.micro` (~USD 0.0104 – 0.0132/jam tergantung region): sekitar **USD 7.60 – USD 9.65 / bulan**.
    - Penyimpanan EBS `gp3` 20 GB (~USD 0.08 – 0.096/GB-bulan): sekitar **USD 1.60 – USD 1.92 / bulan**.
    - Total estimasi kasar: **~USD 9.50 – USD 12 / bulan** (sekitar Rp150.000 – Rp190.000/bulan, belum termasuk biaya *data transfer out* internet apabila backup dikirim keluar region AWS).

## Kendala saat build/run
- **Line Ending CRLF (Windows) vs LF (Linux):** Karena pengembangan dilakukan di Windows, file `provision.sh` sempat berisiko menggunakan *line ending* `\r\n` (CRLF) yang menyebabkan error `no such file or directory` pada shebang `#!/bin/bash` saat dijalankan di container Ubuntu. Solusinya adalah memastikan file `provision.sh` tersimpan dengan format *line ending* `LF` (`\n`) sebelum proses `docker build`.
- **Prompt Interaktif saat Instalasi Paket `apt`:** Pada base image penuh `ubuntu:22.04`, instalasi paket sistem tertentu berpotensi memicu prompt interaktif (seperti konfigurasi zona waktu). Hal ini diantisipasi dengan menambahkan `DEBIAN_FRONTEND=noninteractive` sebelum `apt-get update && apt-get install -y cron rsync`.
- **Persyaratan Permission Cron:** File jadwal di `/etc/cron.d/company-backup` wajib memiliki permission `0644` dan dimiliki `root` agar tidak diabaikan oleh daemon `cron`.

## Bukti otomasi berjalan
- Ringkasan hasil (detail lengkap di folder bukti/):
  1. Image `foodgo-custom-vm` berhasil dibangun dari base image penuh `ubuntu:22.04` dengan paket `cron` dan `rsync` terpasang.
  2. Saat container dijalankan, *initial backup* langsung terbentuk di `/data/backup/backup-20261208-112755` berisi salinan `transaksi_harian.csv` dan `konfigurasi_sistem.conf`.
  3. Setelah menunggu pergantian menit, daemon `cron` secara otomatis mengeksekusi `/opt/provision/run_backup.sh` dan menghasilkan folder backup kedua `/data/backup/backup-20261208-112801` yang tercatat pada `/opt/provision/provision.log`:
     ```text
     2026-12-08 11:27:55 - Provisioning dimulai - simulasi VM baru menyala
     2026-12-08 11:27:55 - Data sumber disiapkan di /data/penting
     2026-12-08 11:27:55 - [CRON] Backup otomatis berhasil ke /data/backup/backup-20261208-112755
     2026-12-08 11:27:55 - Initial backup selesai dijalankan
     2026-12-08 11:27:55 - Daemon cron aktif: jadwal backup otomatis setiap 1 menit terdaftar di /etc/cron.d/company-backup
     2026-12-08 11:27:55 - Provisioning selesai
     2026-12-08 11:28:01 - [CRON] Backup otomatis berhasil ke /data/backup/backup-20261208-112801
     ```
  4. Pemeriksaan `uname -r` di dalam container menunjukkan `6.18.58.1-microsoft-standard-WSL2`, membuktikan container berbagi kernel dengan host.
  5. Screenshot bukti eksekusi disimpan secara manual pada folder `bukti/`.

## Log Penggunaan AI (Level 2)

> Wajib diisi sesuai kebijakan Level 2 di [`../RUBRIK-UMUM.md`](../RUBRIK-UMUM.md). Tulis "Tidak memakai AI" pada baris pertama jika memang tidak dipakai. Hanya untuk brainstorming ide/outline — bukan untuk kode/analisis/teks akhir.

| Tanggal | Tool AI | Prompt yang diberikan | Ringkasan saran/ide AI | Bagaimana diolah jadi tulisan/kode sendiri |
|---|---|---|---|---|
| 8 Desember 2026 | Gemini | Apa saja skenario otomasi server Linux yang cocok untuk simulasi IaaS di container Ubuntu 22.04 dan apa perbedaan teknis utama antara container dengan VM cloud asli? | Menyarankan opsi backup terjadwal menggunakan cron + rsync, log rotation, atau health check, serta menjelaskan perbedaan isolasi kernel (shared kernel vs hypervisor) dan estimasi instance AWS EC2 t2.micro/t3.micro. | Kami memilih skenario backup otomatis terjadwal dengan `cron` + `rsync`, mengimplementasikannya pada `Dockerfile` dan `provision.sh`, menguji langsung di Docker Desktop (termasuk verifikasi `uname -r` dan uji penghapusan baris `tail -f /dev/null` serta `chmod +x`), lalu menyusun analisis berdasarkan hasil pengujian nyata. |
