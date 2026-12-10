# Jurnal Proses — Tugas 12

## Platform PaaS dipilih
- Nama platform & alasan:
  Kami memilih **Render** (layanan *Web Service — Free Tier*).
  - **Alasan pemilihan:**
    1. **Gratis tanpa kartu kredit:** Tier gratis Render cukup mendaftar menggunakan akun GitHub tanpa memerlukan verifikasi kartu kredit sama sekali.
    2. **Integrasi GitHub otomatis (*Git-push deploy*):** Setiap kali ada *commit* baru pada branch `main`, Render otomatis menarik kode, menjalankan `pip install -r requirements.txt`, dan menyalakan server produksi menggunakan `gunicorn`.
    3. **Manajemen infrastruktur otomatis:** Render langsung menyediakan *reverse proxy*, TLS/HTTPS (sertifikat SSL otomatis), routing port melalui environment variable `$PORT`, serta pemantauan kesehatan (*health check*) pada endpoint `/health`.

- Langkah konfigurasi di dashboard platform (Render):
  1. Login ke dashboard Render menggunakan akun GitHub dan pilih menu **New + → Web Service**.
  2. Hubungkan repositori GitHub `komputasi-awan-dan-terdistribusi`.
  3. Isi konfigurasi layanan:
     - **Root Directory:** `tugas-12-implementasi-paas/app` (agar Render membaca `requirements.txt` dan `app.py` di subfolder tersebut).
     - **Runtime:** `Python 3`.
     - **Build Command:** `pip install -r requirements.txt`.
     - **Start Command:** `gunicorn app:app --bind 0.0.0.0:$PORT`.
     - **Instance Type:** `Free` ($0/month).
     - **Health Check Path:** `/health`.
     - **Environment Variable (opsional):** `NAMA_KELOMPOK` jika ingin mengganti nama kelompok tanpa mengubah kode.
  4. Klik **Create Web Service** dan tunggu proses build & deploy selesai hingga status berubah menjadi **Live**.

- Analisis Tanggung Jawab (Shared Responsibility: PaaS vs IaaS Tugas 11):
  | Aspek Pengelolaan | Tugas 11 (IaaS / Custom VM) | Tugas 12 (PaaS — Render) |
  |---|---|---|
  | **Hardware fisik, jaringan, & hypervisor** | Penyedia Cloud | Penyedia PaaS |
  | **Sistem Operasi & OS Security Patching** | **Pengguna** (memilih `ubuntu:22.04`, update `apt`) | **Penyedia PaaS** (dikelola otomatis) |
  | **Instalasi Runtime & Paket Sistem** | **Pengguna** (install cron, rsync, Python manual) | **Penyedia PaaS** (otomatis mendeteksi Python & `requirements.txt`) |
  | **Konfigurasi Web Server, Port, & TLS/HTTPS** | **Pengguna** (setup Nginx/port/sertifikat SSL manual) | **Penyedia PaaS** (auto-routing `$PORT` & sertifikat HTTPS gratis otomatis) |
  | **Kode Aplikasi & Dependensi (`app.py`, `requirements.txt`)** | **Pengguna** | **Pengguna** |
  | **Environment Variables & Health Check Path** | **Pengguna** | **Pengguna** |

- Kapan IaaS / Kontainer Custom (Tugas 11) Lebih Tepat Dibanding PaaS:
  - Jika aplikasi membutuhkan **library sistem operasi khusus, driver perangkat keras, atau daemon latar belakang level OS** yang tidak tersedia di *buildpack* standar PaaS (misalnya `cron` sistem, `rsync`, driver GPU/CUDA, atau library C++ biner khusus yang memerlukan kompilasi kernel/OS spesifik).
  - Pada PaaS standar seperti Render Free Tier, pengguna tidak memiliki akses `root` untuk menginstall paket OS lewat `apt-get` atau memodifikasi konfigurasi sistem di luar lingkungan runtime aplikasi. Dalam kondisi tersebut, pendekatan **IaaS** atau **kontainer Docker custom** seperti pada Tugas 11 jauh lebih tepat.

## Kendala saat deploy
- Error build/start yang ditemui dan cara mengatasinya:
  1. **Lokasi Subfolder Aplikasi (`Root Directory`):** Karena file `app.py` dan `requirements.txt` berada di dalam subfolder `tugas-12-implementasi-paas/app/` (bukan di root repositori), platform PaaS akan gagal mendeteksi `requirements.txt` saat build jika *Root Directory* dibiarkan kosong. Solusinya adalah mengatur **Root Directory** ke `tugas-12-implementasi-paas/app` pada pengaturan dashboard Render.
  2. **Binding Port Dinamis (`$PORT`):** Pada saat pengujian lokal aplikasi berjalan di port default `5000`, namun di environment PaaS port ditentukan secara dinamis oleh platform melalui environment variable `PORT`. Hal ini diatasi dengan `port = int(os.environ.get("PORT", 5000))` di `app.py` serta parameter `--bind 0.0.0.0:$PORT` pada `gunicorn`.
  3. **Cold Start / Auto-Sleep pada Free Tier:** Pada tier gratis Render, layanan akan masuk mode *sleep* setelah 15 menit tidak ada trafik, sehingga request pertama setelah tidur membutuhkan waktu ~30–50 detik untuk bangun kembali (*cold start*). Solusinya adalah memastikan endpoint `/health` ringan dan mengakses link sebelum jadwal penilaian.

## Link aplikasi aktif
- URL Publik: *(isi dengan URL live dari Render setelah deploy, misal `https://foodgo-paas-xxxx.onrender.com` dan `https://foodgo-paas-xxxx.onrender.com/health`)*
- Hasil uji lokal sebelum deploy (`app.test_client()` / `http://localhost:5000`):
  - `GET /` → HTTP `200 OK` menampilkan `FoodGo PaaS Service`, nama kelompok, dan waktu server terkini.
  - `GET /health` → HTTP `200 OK` mengembalikan JSON `{"kelompok": "Kelompok FoodGo", "status": "ok", "timestamp": "..."}`.

## Log Penggunaan AI (Level 2)

> Wajib diisi sesuai kebijakan Level 2 di [`../RUBRIK-UMUM.md`](../RUBRIK-UMUM.md). Tulis "Tidak memakai AI" pada baris pertama jika memang tidak dipakai. Hanya untuk brainstorming ide/outline — bukan untuk kode/analisis/teks akhir.

| Tanggal | Tool AI | Prompt yang diberikan | Ringkasan saran/ide AI | Bagaimana diolah jadi tulisan/kode sendiri |
|---|---|---|---|---|
| 9 Desember 2026 | Gemini | Apa saja langkah konfigurasi deploy aplikasi Flask pada subfolder repositori GitHub ke Render Free Tier dan bagaimana perbandingan Shared Responsibility antara PaaS dan IaaS? | Menyarankan pengaturan Root Directory ke subfolder aplikasi, penggunaan Gunicorn dengan binding `$PORT`, serta merangkum pembagian tanggung jawab OS, runtime, TLS, dan kode aplikasi antara pengguna dan platform. | Kami melengkapi endpoint `/` dan `/health` pada `app/app.py`, melakukan uji coba lokal, menyusun tabel perbandingan konkret PaaS vs IaaS (Tugas 11), serta mendokumentasikan langkah konfigurasi Render pada `JURNAL.md`. |
