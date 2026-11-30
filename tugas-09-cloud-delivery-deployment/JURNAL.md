# Jurnal Proses — Tugas 9

## Diskusi deployment model
- Opsi yang dipertimbangkan dan kenapa akhirnya memilih salah satu:
  1. **Opsi 1 — Public Cloud Murni:** Dipertimbangkan karena keunggulan *rapid elasticity* dan minim belanja modal (CapEx). Namun opsi ini **ditolak** karena bertentangan dengan prinsip kedaulatan data (*data sovereignty*) dan regulasi UU Perlindungan Data Pribadi (UU PDP No. 27/2022). Data biometrik (sidik jari, iris, foto wajah) adalah data pribadi spesifik yang tidak boleh berada di infrastruktur pihak ketiga yang rentan yurisdiksi ekstrateritorial asing (*US CLOUD Act*) serta risiko *side-channel attack* pada lingkungan *multi-tenant*.
  2. **Opsi 2 — Private Cloud Murni (Pusat Data Nasional / On-Premise):** Menjamin kendali fisik dan hukum 100% di tangan negara. Namun opsi ini **ditolak** jika berdiri sendiri karena ketiadaan elastisitas instan (*poor elasticity*). Menghadapi pola akses yang sangat timpang (lonjakan puluhan kali lipat saat musim Pemilu atau PPDB online sekolah), pemerintah harus melakukan *overprovisioning* server fisik raksasa yang 90% waktunya akan menganggur (*idle*), serta rentan mengalami *downtime* fatal akibat lambatnya siklus pengadaan perangkat keras (3–6 bulan).
  3. **Opsi 3 — Community Cloud:** Bagus untuk koordinasi antar kementerian/lembaga pemerintah, tetapi tidak fleksibel untuk melayani ribuan instansi non-pemerintah (bank umum untuk KYC nasabah, perusahaan fintech, operator telekomunikasi) serta akses jutaan masyarakat umum.
  4. **Pilihan Akhir — Hybrid Cloud:** Kami memutuskan memilih **Hybrid Cloud**, yaitu memadukan **Sovereign Private Cloud (Pusat Data Nasional / PDN)** untuk *Core Data Tier* (database master kependudukan, mesin biometrik ABIS, dan Hardware Security Module) dengan **Elastic Public Cloud** untuk *Integration & Edge Tier* (Cloud WAF, API Gateway, tokenized cache, dan message queue buffer). Kedua domain dihubungkan melalui *Dedicated Redundant Leased Line (MPLS)* terenkripsi IPsec AES-256 GCM berarsitektur *Zero Trust*.

- Justifikasi berdasarkan 5 Karakteristik Esensial NIST SP 800-145:
  1. **On-Demand Self-Service:** Ribuan instansi mitra (bank, kepolisian, pemda) dapat memprovisi kredensial API, mendaftarkan sertifikat mTLS, dan meminta kuota akses secara mandiri melalui *Developer Portal* tanpa memerlukan intervensi manual administrator IT pusat setiap kali ada integrasi baru.
  2. **Broad Network Access:** Layanan dapat diakses secara heterogen lintas jaringan: instansi pemerintah terhubung via Jaringan Intra Pemerintah (JIP) / VPN privat, lembaga finansial swasta mengakses via *secure RESTful API* over mTLS (HTTPS), dan masyarakat umum dapat mengecek status KTP-el melalui peramban web/ponsel.
  3. **Resource Pooling:** Sumber daya komputasi dan basis data di PDN disatukan (*pooled*) untuk melayani multi-tenant instansi pemerintah dengan isolasi logis ketat (*VLAN micro-segmentation*, *tenant namespaces*, dan RBAC). Di segmen *public cloud*, kumpulan sumber daya penyedia cloud dimanfaatkan secara elastis untuk menyerap lonjakan *ingress traffic*.
  4. **Rapid Elasticity:** Klaster *API Gateway* dan *worker* kontainer di segmen *public cloud* dapat melakukan auto-scaling horizontal (HPA) dalam hitungan detik saat terjadi *flash crowd* (misal saat pendaftaran PPDB serentak atau pemungutan suara Pemilu), lalu otomatis *scale-down* saat beban normal untuk menghemat biaya operasional.
  5. **Measured Service:** Setiap panggilan verifikasi kependudukan diukur dan dicatat telemetrinya secara otomatis (jumlah *query*, kuota per instansi, latensi, kode status) untuk akuntabilitas, penagihan PNBP bagi sektor komersial, deteksi anomali *fraud*, dan audit kepatuhan regulasi PDP.

- Analisis Keseimbangan Kerahasiaan (UU PDP) vs Skalabilitas:
  - **Kerahasiaan:** Data master dan biometrik wajib 100% berada di *Private Cloud* Pusat Data Nasional (PDN) yang dienkripsi menggunakan *Hardware Security Module* (HSM) FIPS 140-2 Level 3, sehingga kedaulatan data tetap berada di bawah yurisdiksi Republik Indonesia.
  - **Skalabilitas:** Lonjakan trafik diserap terlebih dahulu oleh lapisan *Public Cloud Edge* (WAF, API Gateway, Redis Cache, dan Kafka Queue Buffer). Public cloud hanya menangani verifikasi berbasis token/hash dan **tidak pernah menyimpan data biometrik mentah maupun NIK plaintext**, sehingga skalabilitas ekstrem tercapai tanpa mengorbankan kerahasiaan data.

- Analisis Risiko Spesifik & Mitigasinya:
  1. **Risiko Kebocoran Data di Batas Jaringan Hybrid (*Boundary Breach / Egress Leak*):** Potensi penyadapan data saat melintasi segmen public dan private cloud.
     - *Mitigasi:* Menerapkan prinsip *Data Tokenization & Blind Matching* (public cloud hanya memproses hash/token acak), enkripsi ganda (*double encryption*: IPsec VPN AES-256 GCM pada Layer 3 dan mTLS 1.3 pada Layer 7), serta isolasi *Zero-Trust Boundary Gateway* di mana kunci enkripsi hanya tersimpan pada HSM fisik PDN.
  2. **Risiko *Connection Exhaustion* & *Cascading Crash* pada Database Inti saat Lonjakan Ekstrem:** Permintaan konkuren jutaan *query* dari gateway publik yang dapat melumpuhkan basis data master di private cloud (*thundering herd*).
     - *Mitigasi:* Penampungan antrean asinkron menggunakan *Apache Kafka Message Queue Buffer* (mencegah query langsung tembus ke database secara sinkron), *Tokenized In-Memory Caching (Redis Cluster)* untuk meredam 70-80% query pengecekan status berulang, serta *Adaptive Rate Limiting & QoS Prioritization* yang mengutamakan instansi penegak hukum dan darurat.

- Skenario Tandingan (Dukcapil Daerah 3T Tanpa Private Cloud Lokal & Minim SDM):
  - *Masalah:* Ratusan Dukcapil di daerah terluar/terpencil tidak memiliki anggaran untuk server private cloud lokal, memiliki internet lambat/sering putus, dan minim tenaga ahli keamanan informasi.
  - *Solusi Arsitektur:* 
    1. Instansi daerah diposisikan murni sebagai konsumen **SaaS (Software as a Service)** via peramban web tanpa perlu mengelola server lokal.
    2. Akses dilewatkan melalui **Jaringan Intra Pemerintah (JIP / SD-WAN)** menggunakan protokol ringan berukuran kecil (**gRPC / Protobuf**) yang menghemat bandwidth hingga 80%.
    3. Untuk daerah yang mengalami pemadaman internet total, disediakan perangkat baca mandiri (*Secure KTP-el Reader* dengan modul SAM berstandar nasional) yang dapat melakukan verifikasi kriptografi chip secara *offline* (*match-on-card*), lalu melakukan rekonsiliasi *batch delta* terenkripsi saat koneksi kembali tersedia.

- Diagram Arsitektur Pendukung:
  Telah dibuat diagram arsitektur teknis standar industri (non-AI slop) yang tersimpan di `bukti/arsitektur_cloud_kependudukan.png`:

  ![Arsitektur Hybrid Cloud Kependudukan](bukti/arsitektur_cloud_kependudukan.png)

## Diskusi service model per komponen
- Pemetaan komponen sistem ke service model (IaaS / PaaS / SaaS):
  1. **Database Inti Kependudukan (Master DB) — IaaS (Sovereign Private Cloud - PDN):**
     - *Alasan:* Membutuhkan kendali penuh atas konfigurasi sistem operasi kernel, partisi storage terenkripsi (*Full Disk Encryption LUKS AES-256*), arsitektur replikasi database terdistribusi *active-active*, serta kepatuhan audit UU PDP di mana media penyimpanan fisik harus sepenuhnya berada di bawah kendali negara tanpa perantara pihak ketiga.
  2. **Mesin Verifikasi Biometrik (ABIS 1:1 & 1:N) — IaaS Bare-Metal (Sovereign Private Cloud - PDN):**
     - *Alasan:* Algoritma pencocokan sidik jari, iris mata, dan pengenalan wajah menuntut instruksi komputasi berkinerja tinggi (GPU/AVX) dengan latensi deterministik tanpa *hypervisor overhead* (*noisy neighbor*). Data vektor biometrik merupakan data sensitif yang tidak dapat diubah (*irrevocable*), sehingga wajib dieksekusi di *isolated hardware compute enclave*.
  3. **Hardware Security Module (HSM) — Dedicated Hardware Appliance (PDN):**
     - *Alasan:* Menyimpan kunci enkripsi master (*root keys*) dan sertifikat digital CA nasional dengan sertifikasi keamanan fisik FIPS 140-2 Level 3 (kunci tidak dapat diekstraksi secara fisik maupun digital).
  4. **Public API Gateway & Auth Service — PaaS (Public Cloud Elastic Edge):**
     - *Alasan:* Menggunakan layanan managed container (seperti Managed Kubernetes / API Gateway) agar tim pengembang dapat fokus pada validasi token (OAuth2/JWT), terminasi mTLS instansi, dan penegakan kuota *rate limit* tanpa terbebani tugas pemeliharaan OS, *patching*, atau plumbing *load balancer*. Mendukung *Horizontal Pod Autoscaler* (HPA) otomatis saat lonjakan akses.
  5. **Tokenized In-Memory Cache (Redis Cluster) — PaaS (Public Cloud Elastic Edge):**
     - *Alasan:* Menyimpan status hash NIK aktif dan token sesi dengan masa kedaluwarsa (*TTL*) singkat guna meredam beban query repetitif perbankan/KYC. Dikelola secara PaaS untuk failover multi-zona otomatis. Kebijakan ketat: tidak menyimpan data biometrik mentah maupun NIK plaintext.
  6. **Asynchronous Message Queue (Kafka Buffer) — PaaS (Public Cloud Elastic Edge):**
     - *Alasan:* Berfungsi sebagai peredam kejut (*shock absorber*) untuk menampung jutaan transaksi verifikasi massal saat beban puncak. Menjamin keandalan antrean (*zero message loss*) dan mendistribusikan beban ke database inti di private cloud secara bertahap dan teratur.
  7. **Core Ingress & Integration Bus (ESB) — Private PaaS (Sovereign Private Cloud):**
     - *Alasan:* Klaster microservices internal untuk menerima permintaan terverifikasi dari gateway publik, melakukan validasi otorisasi berbasis peran (RBAC), serta mendistribusikan panggilan ke database master atau mesin biometrik.
  8. **Portal Layanan Mandiri Warga Negara — SaaS (Public Cloud Web Application):**
     - *Alasan:* Warga negara cukup mengakses antarmuka pengecekan status KTP-el melalui peramban web modern tanpa perlu menginstal dependensi perangkat lunak apa pun. Dilengkapi mekanisme penyensoran data (*data masking*) otomatis (misal NIK `3201************`, nama disensor sebagian).
  9. **Dashboard Pemantauan Kuota Instansi — SaaS (Public Cloud Web Application):**
     - *Alasan:* Antarmuka web siap pakai bagi administrator bank, kepolisian, dan Dukcapil daerah untuk memantau sisa kuota API harian, log transaksi, dan performa latensi secara real-time.
  10. **Immutable Audit Trail & Compliance Log — IaaS (WORM Storage di PDN):**
      - *Alasan:* Penyimpanan log akses kependudukan berbasis *Write Once, Read Many* (WORM) yang tidak dapat diubah atau dihapus (*tamper-proof*) sebagai bukti audit kepatuhan hukum forensik UU PDP.

- Alur Interaksi End-to-End (Skenario KYC Bank):
  1. Bank mengirimkan request verifikasi nasabah via mTLS ke *Public API Gateway*.
  2. Gateway memeriksa kuota pada *Redis Cache*; jika status hash NIK sudah ada dan valid (cache hit), langsung mengembalikan status tanpa membebani database pusat.
  3. Jika cache miss atau butuh pencocokan foto biometrik baru, request dimasukkan ke *Kafka Queue* dan diteruskan melalui *Dedicated Interconnect (IPsec)* ke *Core Ingress Bus* di PDN.
  4. Core Bus meminta validasi kunci ke *HSM*, memerintahkan *Mesin Biometrik (ABIS)* mencocokkan wajah, dan memvalidasi NIK ke *Master Database*.
  5. Transaksi dicatat ke *Immutable Audit Trail*, lalu sistem mengembalikan respons sederhana berformat boolean (`VERIFIED: TRUE/FALSE`) ke bank, tanpa membocorkan data kependudukan mentah.

## Log Penggunaan AI (Level 2)

> Wajib diisi sesuai kebijakan Level 2 di [`../RUBRIK-UMUM.md`](../RUBRIK-UMUM.md). Tulis "Tidak memakai AI" pada baris pertama jika memang tidak dipakai. Hanya untuk brainstorming ide/outline — bukan untuk kode/analisis/teks akhir.

| Tanggal | Tool AI | Prompt yang diberikan | Ringkasan saran/ide AI | Bagaimana diolah jadi tulisan/kode sendiri |
|---|---|---|---|---|
| 30 November 2026 | Gemini | Bagaimana memetakan karakteristik esensial NIST SP 800-145 dan trade-off kerahasiaan vs skalabilitas pada Sistem Data Kependudukan Nasional? | Menyarankan konsep arsitektur Hybrid Cloud: memisahkan Core Data Store di Private Cloud dan API Gateway / Caching di Public Cloud untuk elastisitas, serta menguraikan 5 karakteristik NIST. | Kami mengontekstualisasikannya secara spesifik ke regulasi Indonesia (UU PDP No. 27/2022, Perpres SPBE No. 95/2018, Pusat Data Nasional / PDN), merinci pola beban musiman (PPDB dan Pemilu serentak), serta menyusun mekanisme tokenization perbatasan jaringan. |
| 30 November 2026 | Gemini | Rekomendasikan pemetaan service model IaaS vs PaaS vs SaaS untuk komponen-komponen sistem kependudukan: Master DB, Biometric ABIS, API Gateway, Redis, dan Web Warga. | Memberikan saran pembagian tier: database inti dan mesin komputasi biometrik masuk IaaS, gateway dan messaging queue masuk PaaS, serta antarmuka web warga masuk SaaS. | Kami menyusun perincian teknis lengkap, merancang integrasi Hardware Security Module (HSM) FIPS 140-2 Level 3 dan WORM Storage untuk audit forensik, serta menetapkan aturan isolasi agar data biometrik mentah tidak pernah masuk ke public cloud. |
| 30 November 2026 | Gemini | Apa skenario tandingan yang relevan untuk sistem kependudukan nasional dan bagaimana solusinya jika instansi daerah tidak punya infrastruktur private cloud sendiri? | Menyarankan skenario disparitas infrastruktur daerah 3T dengan solusi model SaaS terpusat, kompresi protokol jaringan, dan verifikasi offline berbasis kriptografi kartu pintar. | Kami mengembangkan skenario tandingan ini menjadi analisis mandiri komprehensif yang mencakup integrasi JIP/SATRIA-1, protokol Protobuf/gRPC, pembaca KTP-el berbasis modul SAM berstandar nasional, dan mekanisme rekonsiliasi delta terenkripsi. |
