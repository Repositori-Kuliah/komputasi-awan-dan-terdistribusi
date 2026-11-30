# Tugas 10 (Pekan 10) — Arsitektur Cloud yang Skalabel

**Materi terkait:** Workload Distribution, Resource Pooling, Dynamic/Horizontal/Vertical Scalability, Load Balancing.

## Studi Kasus

Situs web tiket konser "TicketGo" **mogok total** karena tidak mampu menangani lonjakan **1 juta pengguna dalam 1 menit** saat penjualan tiket dibuka (fenomena *thundering herd*). Server tunggal mereka kehabisan koneksi dan CPU 100% dalam hitungan detik.

## Tugas Kelompok

Simulasikan (di laptop, memakai Docker Compose) sebuah arsitektur dengan **Load Balancer** di depan **beberapa instance aplikasi identik**, lalu buktikan dengan load test sederhana bahwa distribusi beban benar-benar terjadi.

### Yang Sudah Disediakan

- `app/app.py` — skeleton server HTTP super sederhana yang mengembalikan ID instance-nya sendiri (supaya kalian bisa melihat request mana ditangani instance mana).
- `nginx/nginx.conf` — skeleton konfigurasi Nginx sebagai Load Balancer, dengan 3 backend (`app1`, `app2`, `app3`).
- `docker-compose.yml` — skeleton yang menjalankan 3 instance `app` + 1 `nginx` sebagai LB.
- `load_test.py` — skeleton script pengirim request konkuren untuk menguji distribusi beban.

### Langkah Kerja

1. Lengkapi `# TODO` di `app/app.py` (kembalikan `INSTANCE_ID` dari environment variable di response).
2. Lengkapi `# TODO` di `nginx/nginx.conf` (buat `upstream` block berisi 3 backend, gunakan di `proxy_pass`).
3. Jalankan:
   ```bash
   docker compose up --build
   ```
4. Lengkapi `load_test.py` untuk mengirim **N request konkuren** (mis. 300 request, 30 thread) ke `http://localhost:8080/`, lalu hitung berapa kali masing-masing instance (`app1`/`app2`/`app3`) menangani request — buktikan beban **terdistribusi**, bukan selalu ke satu instance saja.
5. **Simulasikan scale-up manual**: tambah 1 instance lagi (`app4`) di `docker-compose.yml` + `nginx.conf`, restart, ulangi load test, bandingkan distribusi beban.
6. **Simulasikan Vertical Scaling** untuk perbandingan: jalankan **1 instance saja** tapi beri batas resource lebih besar (`docker run --cpus=2 --memory=1g ...` atau field `deploy.resources` di compose), lakukan load test yang sama, catat latensi/kegagalan dibanding skenario horizontal 3 instance.

## Analisis yang Wajib Ditulis di `README.md`

1. Bukti distribusi beban (angka request per instance) dari load test horizontal.
2. Perbandingan hasil **Horizontal Scaling (3-4 instance kecil)** vs **Vertical Scaling (1 instance besar)** — mana yang lebih tangguh untuk skenario *thundering herd* seperti TicketGo, dan kenapa.
3. Jelaskan **keterbatasan simulasi ini** dibanding *auto-scaling* cloud sungguhan (mis. AWS Auto Scaling Group): di sini kalian menambah instance **manual**, sedangkan cloud asli menambah/mengurangi instance **otomatis berdasarkan metrik** (CPU, jumlah request) tanpa campur tangan manusia. Jelaskan komponen apa yang dibutuhkan agar proses manual kalian bisa jadi otomatis (mis. metric collector + auto-scaler + health check).

---

### Hasil Analisis & Bukti Eksperimen

#### 1. Bukti Distribusi Beban (Hasil Load Test Horizontal)

Pengujian beban dilakukan dengan mengirim **300 request konkuren** (dibatasi 30 thread aktif simultan melalui `threading.Semaphore`) ke Load Balancer Nginx di `http://localhost:8080/`.

- **Skenario 3 Instance (`app1`, `app2`, `app3`):**
  - **Durasi Eksekusi:** 0.88 detik
  - **Distribusi Request:**
    - `app1`: 100 request (33.3%)
    - `app2`: 100 request (33.3%)
    - `app3`: 100 request (33.3%)
  - **Analisis:** Algoritma Round-Robin bawaan Nginx membagi beban secara sempurna dengan rasio simetris 1:1:1. Tidak ada satupun server yang mengalami *overload*.
  - **Bukti Gambar:**
    - Status Kontainer: ![Compose 3 Instance](bukti/01_docker_compose_up_3_instances.png)
    - Hasil Load Test: ![Load Test 3 Instance](bukti/02_load_test_horizontal_3_instances.png)

- **Skenario Scale-Up 4 Instance (`app1`, `app2`, `app3`, `app4`):**
  - **Durasi Eksekusi:** 0.83 detik (mengalami peningkatan kecepatan sekitar 5.7%)
  - **Distribusi Request:**
    - `app1`: 75 request (25.0%)
    - `app2`: 75 request (25.0%)
    - `app3`: 75 request (25.0%)
    - `app4`: 75 request (25.0%)
  - **Analisis:** Begitu `app4` ditambahkan ke dalam blok upstream Nginx, beban langsung terbagi secara proporsional menjadi 25% per instance. Beban masing-masing server berkurang dari 100 menjadi 75 request, meningkatkan *headroom* kapasitas sistem.
  - **Bukti Gambar:**
    - Status Kontainer: ![Compose 4 Instance](bukti/03_docker_compose_up_4_instances.png)
    - Hasil Load Test: ![Load Test 4 Instance](bukti/04_load_test_horizontal_4_instances.png)

- **Skenario Uji Kegagalan (1 Instance Dimatikan — `app2` Down):**
  - **Durasi Eksekusi:** 11.44 detik
  - **Distribusi Request:**
    - `app1`: 80 request (sukses)
    - `app3`: 80 request (sukses)
    - `app4`: 80 request (sukses)
    - `ERROR`: 60 request (timeout / connection refused ke `app2`)
  - **Analisis:** Sistem tidak mengalami *total blackout*; 240 request (80%) tetap sukses dilayani oleh 3 node yang sehat. Lonjakan durasi ke 11.44 detik disebabkan Nginx menunggu batas timeout koneksi sebelum membuang request yang terlanjur dirutekan ke `app2`.
  - **Bukti Gambar:**
    - Hasil Load Test: ![Failure Test](bukti/06_load_test_instance_failure_app2_down.png)

---

#### 2. Perbandingan Horizontal Scaling vs Vertical Scaling untuk Kasus "TicketGo"

- **Hasil Eksperimen Vertical Scaling (1 Server Besar: 2 CPU, 1 GB RAM):**
  - **Durasi Eksekusi:** 0.78 detik
  - **Distribusi Request:** `single_large_app`: 300 request (100.0%)
  - **Bukti Gambar:** ![Vertical Scaling](bukti/05_load_test_vertical_scaling.png)

- **Analisis Ketangguhan untuk Skenario *Thundering Herd* TicketGo:**
  Dalam skenario serbuan **1 juta pengguna dalam 1 menit** saat penjualan tiket dibuka, **Horizontal Scaling jauh lebih tangguh** dibandingkan Vertical Scaling karena alasan fundamental berikut:

  1. **Eliminasi Single Point of Failure (SPoF):**  
     Pada Vertical Scaling, seluruh nasib sistem bertumpu pada 1 proses server. Jika proses tersebut kehabisan batas *file descriptor* OS, mengalami *deadlock*, atau *Out-of-Memory* (OOM) crash akibat lonjakan 1 juta koneksi konkuren, maka **100% pengguna akan mengalami kegagalan total (sistem padam total)**. Sebaliknya, pada Horizontal Scaling, jika 1 atau 2 instance tumbang akibat beban kejut, instance lainnya tetap beroperasi melayani transaksi pengguna.
  2. **Batas Keras Skalabilitas (*Hardware Ceiling*):**  
     Vertical scaling memiliki batasan fisik perangkat keras (maksimum core CPU dan RAM pada motherboard server tunggal). Selain itu, menambah kapasitas server vertikal mengharuskan proses *restart* (*downtime*), yang mustahil dilakukan di tengah-tengah penjualan tiket konser. Horizontal scaling dapat diperluas nyaris tanpa batas (*near-infinite elastic pooling*) secara daring (*zero-downtime*).
  3. **Efisiensi Biaya Operasional (Elastic Cost):**  
     Tiket konser hanya diserbu selama beberapa jam saat *war ticket*. Dengan horizontal scaling, sistem bisa memakai 50 instance saat jam penjualan, lalu di-*scale down* kembali menjadi 2 instance setelah penjualan selesai. Pada vertical scaling, Anda dipaksa membayar biaya sewa server super besar terus-menerus meskipun di hari biasa pengguna sangat sepi.

---

#### 3. Keterbatasan Simulasi Dibanding Auto-Scaling Cloud Sungguhan

Simulasi di atas memiliki keterbatasan utama yaitu **bersifat manual dan reaktif**: penambahan instance kontainer mengharuskan manusia mengubah berkas `docker-compose.yml`, mengedit `nginx.conf`, dan menjalankan ulang perintah restart secara manual.

Agar sistem ini dapat menjadi **arsitektur *Auto-Scaling* otomatis kelas produksi** (seperti AWS Auto Scaling Group atau Kubernetes HPA), dibutuhkan 3 komponen kunci:

1. **Metric Collector & Monitoring Agent (misal: Prometheus / AWS CloudWatch):**  
   Agen pemantau yang bertugas mengumpulkan metrik performa secara *real-time* dengan frekuensi sub-detik (utilisasi CPU, konsumsi RAM, *active network connections*, dan *Request per Second* / RPS).
2. **Auto-Scaler Controller & Policy Engine (misal: Kubernetes HPA / AWS Auto Scaling):**  
   Komponen pengendali yang terus-menerus membandingkan metrik riil dengan ambang batas (*threshold policy*). Contoh aturan: *"Jika rata-rata utilisasi CPU seluruh backend > 75% atau antrean request > 500 RPS selama 30 detik, otomatis perbanyak pod/instance sebanyak +3 node hingga batas maksimum 50 node"*. Ketika beban turun di bawah 30%, controller otomatis melakukan terminasi node secara bertahap (*scale down / cooldown period*).
3. **Health Check Probes (Liveness & Readiness Probes):**  
   Load Balancer harus memiliki mekanisme pemeriksaan kesehatan proaktif ke endpoint `/healthz`. Jika suatu instance mengalami kegagalan atau tidak merespons dalam 1 detik, Load Balancer secara instan mencabut node tersebut dari daftar routing (*zero-downtime drain*), dan memerintahkan orkestrator untuk merestart kontainer yang rusak sehingga pengguna tidak akan pernah menerima pesan error (HTTP 502).

## Struktur Submission

```
tugas-10-arsitektur-cloud-skalabel/
├── README.md
├── JURNAL.md
├── docker-compose.yml
├── app/
│   └── app.py
├── nginx/
│   └── nginx.conf
├── load_test.py
└── bukti/          # Output load test (horizontal vs vertical), screenshot docker compose ps
```

## Rubrik Penilaian (Tugas 10)

| Komponen | Bobot | Kriteria |
|---|---|---|
| LB & multi-instance berjalan | 30% | Nginx berhasil mendistribusikan request ke ≥3 instance berbeda |
| Load test & bukti distribusi | 25% | Angka konkret request per instance, bukan klaim tanpa data |
| Analisis Horizontal vs Vertical | 25% | Perbandingan berbasis hasil eksperimen sendiri, bukan teori generik |
| Analisis keterbatasan vs auto-scaling nyata | 10% | Paham perbedaan simulasi manual vs mekanisme otomatis di cloud asli |
| Proses & kontribusi kelompok | 10% | `JURNAL.md`, commit history |

## Batasan Penggunaan AI (Level 2)

Kebijakan **Level 2 (AI Assisted Idea Generation & Structuring)** berlaku — lihat [`../RUBRIK-UMUM.md`](../RUBRIK-UMUM.md). Boleh bertanya konsep umum load balancing ke AI; **tidak boleh** meminta AI menuliskan isi `# TODO` di `app/app.py`, `nginx/nginx.conf`, atau `load_test.py`. Catat pemakaian AI di "Log Penggunaan AI" pada `JURNAL.md`.

- `JURNAL.md` wajib mencatat apa yang terjadi jika satu instance `app` dimatikan saat load test berjalan (jalankan skenario ini dan catat hasilnya, jangan cuma diklaim tanpa data).
