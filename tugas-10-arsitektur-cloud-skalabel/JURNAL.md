# Jurnal Proses — Tugas 10

## Setup Nginx & multi-instance
- Kendala saat konfigurasi upstream:
  1. Penamaan upstream pada blok `upstream app_backend { ... }` harus presisi dan konsisten dengan direktif `proxy_pass http://app_backend;` di dalam blok `location /`.
  2. Resolusi DNS internal antar kontainer ditangani otomatis oleh embedded DNS Docker, sehingga Nginx dapat mengenali hostname `app1`, `app2`, `app3`, dan `app4` pada port 8000 dalam network yang sama.
  3. Format respons pada `app/app.py` harus distandarisasi (`Ditangani oleh instance: <INSTANCE_ID>`) agar parsing pada skrip pengujian `load_test.py` dapat mengekstrak ID instance dengan akurat.

## Hasil Load Test Horizontal (3 instance)
- Distribusi request per instance:
  - Total request: 300 request (30 thread konkuren dibatasi Semaphore)
  - Durasi eksekusi: **0.88 detik**
  - Rincian distribusi beban:
    - `app1`: 100 request (33.3%)
    - `app2`: 100 request (33.3%)
    - `app3`: 100 request (33.3%)
  - Analisis: Algoritma Round-Robin Nginx membagi beban kerja secara seimbang dan simetris dengan rasio 1:1:1 tanpa ada satu server pun yang menerima beban berlebih.
  - Bukti tangkapan layar: `bukti/01_docker_compose_up_3_instances.png` dan `bukti/02_load_test_horizontal_3_instances.png`.

## Hasil Skenario Kegagalan (1 instance dimatikan saat load test)
- Temuan saat `app2` dimatikan (`docker compose stop app2`):
  - Total request: 300 request (30 thread konkuren)
  - Durasi eksekusi: **11.44 – 12.71 detik** (mengalami lonjakan durasi signifikan)
  - Rincian distribusi beban:
    - `app1`: 80 request (sukses)
    - `app3`: 80 request (sukses)
    - `app4`: 80 request (sukses)
    - `ERROR`: 60 request (mengalami error/timeout ke `app2`)
  - Analisis:
    1. Sistem membuktikan ketangguhan arsitektur multi-instance karena **tidak mengalami total downtime (tanpa Single Point of Failure)**; sebanyak 240 request (80%) tetap berhasil dilayani dengan normal oleh tiga instance yang sehat.
    2. Durasi pengujian melonjak dari ~0.8 detik menjadi 11.44 detik karena Nginx menunggu batas timeout soket saat mencoba menghubungi `app2` yang mati sebelum mengembalikan respons kegagalan (502 Bad Gateway / Connection Error).
  - Bukti tangkapan layar: `bukti/06_load_test_instance_failure_app2_down.png`.

## Hasil Setelah Scale-up (4 instance)
- Distribusi request per instance:
  - Total request: 300 request (30 thread konkuren)
  - Durasi eksekusi: **0.83 detik** (lebih cepat dibandingkan 3 instance)
  - Rincian distribusi beban:
    - `app1`: 75 request (25.0%)
    - `app2`: 75 request (25.0%)
    - `app3`: 75 request (25.0%)
    - `app4`: 75 request (25.0%)
  - Analisis: Penambahan instance baru `app4` langsung diserap oleh Nginx secara otomatis; beban terbagi rata persis 25% ke masing-masing instance (rasio 1:1:1:1).
  - Bukti tangkapan layar: `bukti/03_docker_compose_up_4_instances.png` dan `bukti/04_load_test_horizontal_4_instances.png`.

## Hasil Vertical Scaling (1 instance besar)
- Latensi/kegagalan dibanding horizontal:
  - Konfigurasi server tunggal: 2 CPU Core, 1 GB RAM (`--cpus=2 --memory=1g`)
  - Total request: 300 request (30 thread konkuren)
  - Durasi eksekusi: **0.78 – 0.80 detik**
  - Rincian distribusi beban:
    - `single_large_app`: 300 request (100.0%)
  - Analisis & Perbandingan dengan Horizontal Scaling:
    1. Dari segi kecepatan, Vertical Scaling sedikit lebih cepat (0.78s vs 0.83s) karena meniadakan overhead perutean jaringan proxy dari Nginx ke backend kontainer lain.
    2. Namun dari segi ketahanan (*resilience*), Vertical Scaling memiliki kelemahan fatal berupa **Single Point of Failure (SPoF)**. Jika kontainer tunggal ini mengalami crash atau memory leak saat serbuan jutaan tiket TicketGo dibuka, seluruh layanan akan mati 100% (total blackout). Sebaliknya, Horizontal Scaling tetap mampu menjaga ketersediaan layanan (*high availability*) meskipun ada node yang tumbang.
  - Bukti tangkapan layar: `bukti/05_load_test_vertical_scaling.png`.

## Log Penggunaan AI (Level 2)

> Wajib diisi sesuai kebijakan Level 2 di [`../RUBRIK-UMUM.md`](../RUBRIK-UMUM.md). Tulis "Tidak memakai AI" pada baris pertama jika memang tidak dipakai. Hanya untuk brainstorming ide/outline — bukan untuk kode/analisis/teks akhir.

| Tanggal | Tool AI | Prompt yang diberikan | Ringkasan saran/ide AI | Bagaimana diolah jadi tulisan/kode sendiri |
|---|---|---|---|---|
| 30 November 2026 | Gemini | Bagaimana membandingkan trade-off antara Horizontal Scaling dan Vertical Scaling dalam konteks kasus lonjakan thundering herd TicketGo? | Menjelaskan konsep SPoF pada vertical scaling, elastisitas pembagian beban pada horizontal scaling, dan penyebab lonjakan latensi saat salah satu backend mati di Nginx. | Kami merancang dan mengeksekusi 4 skenario pengujian riil menggunakan Docker Compose dan Python (3 node, failure node, 4 node, dan 1 node besar), lalu menyajikan angka empiris ke dalam analisis. |
| 30 November 2026 | Gemini | Apa saja komponen utama yang dibutuhkan untuk mengubah simulasi load balancing manual ini menjadi auto-scaling cloud otomatis nyata? | Menyarankan tiga pilar: Metric Collector (Prometheus / CloudWatch), Auto-scaler Controller (HPA / ASG), dan Health Check Probes (Liveness & Readiness Probes). | Kami menguraikan ketiga komponen tersebut secara mendalam di `README.md` dengan menyertakan alur kerja deteksi metrik hingga penyesuaian kapasitas komputasi otomatis. |
