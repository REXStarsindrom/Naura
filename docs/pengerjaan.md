# NAURA: daftar pengerjaan, dari awal sampai akhir

Pasangan dari `rancangan.md` (apa dan kenapa). Dokumen ini: **apa yang dikerjakan,
urutannya, dan kapan dianggap selesai.**

**Aturan git:** commit, push, dan semua operasi git dikerjakan Captain sendiri.
Claude hanya mengubah file di working tree. Langkah yang butuh commit ditulis
"(commit oleh Captain)".

Kode:  **[S]** server Laravel   **[A]** app Flutter   **[O]** infrastruktur / ops
**[D]** keputusan atau dokumen   **[T]** uji manual di perangkat

"Butuh:" = harus selesai dulu. Tugas tanpa "Butuh" bisa dikerjakan kapan saja
dalam fasenya.

---

## Cara kerja di setiap tugas

1. **Kontrak dulu.** Untuk fitur yang menyentuh server dan app: tulis test
   Laravel yang menentukan bentuk JSON-nya, baru app mengikuti.
2. **Test dulu untuk logika uang, kuota, status, dan hak akses.** Setiap aksi
   yang diatur peran punya satu test "peran lain ditolak (403)".
3. **Satu tugas = satu hasil yang bisa dicoba.** Selesai kalau kolom "Selesai
   kalau" terbukti, bukan kalau kodenya sudah ditulis.
4. Perintah bukti: `cd server && php artisan test` dan
   `cd app && flutter analyze && flutter test`. Keduanya hijau sebelum tugas
   dianggap selesai.

---

## Jalur kritis

```
Keputusan (0.1)
   -> Akun + OTP (1.3-1.6)
      -> Join tercatat + dompet (1.8-1.10)
         -> Persetujuan nyata (2.3)
            -> Delivery + driver (3.1-3.5)
               -> Peta + tracking (3.10-3.16)
                  -> Dispatch + push (4.x)
                     -> Uang nyata + AI + rilis (5.x)
```

Server dan app bisa jalan paralel dalam satu fase setelah bentuk JSON-nya
ditetapkan (aturan 1).

---

## Fase 0: Fondasi  (ukuran S)

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 0.1 | **[D]** Jawab keputusan #1 (antar posko/rumah), #2 (pembayaran), #3 (OTP WA/SMS) di `rancangan.md` bagian 11. Sisanya bisa menyusul sebelum fasenya | - | tiga jawaban tercatat |
| 0.2 | **[S]** `.env.example`: `APP_NAME=NAURA`, `APP_DEBUG=false`, catatan produksi. `.env` lokal boleh tetap debug | - | `grep APP_DEBUG server/.env.example` = false |
| 0.3 | **[S]** Buang sisa template: `server/AGENTS.md`, `server/CLAUDE.md`, `package.json` + `vite.config.js`, view welcome + rute `/` di `routes/web.php` (pertahankan `/up`), README bawaan | - | `php artisan test` tetap hijau |
| 0.4 | **[S]** Rate limit: grup API pakai `throttle`, limiter khusus join (mis. 10/menit/user) | - | test: request ke-N+1 dibalas 429 |
| 0.5 | **[A]** Kebijakan retry satu tempat (`ProviderScope(retry: ...)`), hapus `retry` per-provider | - | `flutter test` hijau |
| 0.6 | **[A]** ID app final (usulan `com.naura.app`) di Android (`build.gradle.kts`, namespace) dan iOS (`PRODUCT_BUNDLE_IDENTIFIER`), nama tampil NAURA | - | `flutter build apk --debug` sukses |
| 0.7 | **[A]** Salin foto produk dari `../Naura/assets/images` ke `app/assets/images`, daftarkan di `pubspec.yaml`, tampilkan di kartu patungan dan detail | - | gambar muncul di katalog dan halaman ikut |
| 0.8 | **[O]** Tulis `.github/workflows/ci.yml`: job server (`php artisan test`) dan job app (`flutter analyze` + `flutter test`). Hanya file; push oleh Captain | - | file ada (commit oleh Captain; hijau di GitHub setelah push) |

---

## Fase 1: Akun + pesanan  (ukuran L)  **<- mulai dari sini setelah Fase 0**

### Server

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 1.1 | **[S]** Migrasi `users`: `phone` unik, `role` (warga, mitra_antar, penjual, admin), `rt_id`, `phone_verified_at`; email dan password dibuang atau nullable. Sesuaikan model dan factory | - | `migrate:fresh --seed` sukses |
| 1.2 | **[S]** Tabel `rts` + seeder (RT 04/05/06 RW 03, Kel. Tegallega, nama + koordinat posko) | 1.1 | `GET /api/v1/rts` mengembalikan 3 RT |
| 1.3 | **[S]** Pasang Sanctum (token personal) | 1.1 | test: user bisa dibuatkan token dan memakainya |
| 1.4 | **[S]** OTP: tabel `otp_codes` (kode di-hash, kedaluwarsa 5 menit, maks 5 percobaan), `OtpSender` (interface) + `LogOtpSender` untuk lokal, endpoint `otp/request` dan `otp/verify` (buat user kalau belum ada), rate limit ketat | 1.3 | test: sukses, kode salah, kedaluwarsa, terkunci setelah 5 salah, 429 saat spam, dan kode tetap **tidak aktif** di `APP_ENV=production` |
| 1.5 | **[S]** Pindah rute ke `/api/v1/...`; `GET me`, `PATCH me` (nama, rt_id), `POST logout`. Rute patungan dilindungi `auth:sanctum` | 1.4 | test lama dipindah dan hijau; tanpa token = 401 |
| 1.6 | **[S]** Migrasi `patungans`: `closes_at`, `status` (open, closed, fulfilled, cancelled), `rt_id`; buang `deadline_text`. `tryJoin` ditambah `AND status='open' AND closes_at > now()`. Seeder diperbarui | 1.2 | test: join setelah `closes_at` = 409 (`closed`), kuota tidak berubah |
| 1.7 | **[S]** Tabel `participations` (`patungan_id`, `user_id`, `qty`, `amount`, `status`, `idempotency_key` unik) | 1.6 | migrasi sukses |
| 1.8 | **[S]** Dompet simulasi: `wallets`, `wallet_entries` (ledger, tidak pernah di-update), endpoint saldo + riwayat, top-up simulasi **hanya** di lokal | 1.5 | test: saldo = jumlah entri |
| 1.9 | **[S]** Aksi `JoinPatungan`: satu transaksi DB = `tryJoin` + buat `participation` + debit dompet. Idempotensi lewat `idempotency_key`. Saldo kurang = 422 | 1.7, 1.8 | test: kunci sama = hasil sama tanpa debit dua kali; gagal kuota = tidak ada participation dan tidak ada debit (rollback) |
| 1.10 | **[S]** Scheduler `patungan:close-expired`: yang lewat `closes_at` jadi `fulfilled` (kuota penuh) atau `cancelled` (+ refund otomatis ke dompet) | 1.9 | test dengan waktu palsu: batal = saldo kembali |
| 1.11 | **[S]** `GET me/participations` (Pesanan saya, berjalan dan selesai) | 1.9 | test: user A tidak melihat milik B |

### App

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 1.12 | **[A]** `AuthController` (Riverpod), token di `flutter_secure_storage`, `ApiClient` menambah Bearer dan menangani 401 (keluar otomatis), semua path `/api/v1` | 1.5 | test dengan repository palsu |
| 1.13 | **[A]** Router dengan guard: belum login ke `/login`; layar loading memulihkan sesi | 1.12 | test: tanpa token diarahkan ke login |
| 1.14 | **[A]** Layar Login (nomor HP), OTP (6 kotak, **tanpa kode terisi**), Profil awal (nama, pilih RT) di `features/auth/` | 1.12 | test widget; alur login jalan di emulator |
| 1.15 | **[A]** Shell navigasi bawah (Beranda, Pesanan, Dompet, Profil) mengikuti `me.role`; sapaan memakai nama dari profil | 1.13 | user lain login, nama dan RT ikut berubah |
| 1.16 | **[A]** Patungan: kirim `idempotency_key`, tangani saldo kurang, tampilkan "Sudah ditutup" dan hitung mundur dari `closes_at` | 1.9 | test widget: tombol nonaktif saat ditutup |
| 1.17 | **[A]** Fitur Pesanan (`features/orders/`) dari `me/participations` | 1.11 | berjalan dan selesai tampil dari data nyata |
| 1.18 | **[A]** Fitur Dompet (`features/wallet/`): saldo dan riwayat | 1.8 | saldo turun setelah join |
| 1.19 | **[A]** Beranda warga: tiga kondisi (berjalan, belum ada, ditutup) **diturunkan dari data**, bukan tombol preview | 1.16 | kondisi berubah sendiri saat data berubah |
| 1.20 | **[T]** Uji dua akun di dua perangkat/emulator melawan satu server | semua di atas | dua user join patungan yang sama, kuota benar, Pesanan masing-masing benar, join setelah deadline ditolak |

**Hasil Fase 1:** aplikasi warga yang sungguhan berfungsi, tanpa driver dulu.

---

## Gelombang UX (dari daftar 10 ide Captain, 27 Des 2026)

Dikerjakan di sela Fase 1 sampai 3. Gambar Dribbble hanyalah **inspirasi**, bukan
cetakan: palet merah poster navbar, lencana Visa/PCI di form bayar, dan baris
Bahasa/Password di profil tidak ikut (kita satu bahasa, login OTP, dan lencana
yang tidak kita peroleh adalah klaim palsu). Desain peta belum terlihat (Dribbble
memblokir bot); Captain kirim screenshot sebelum U.9.

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| U.1 | **[S]** Demo kit: `php artisan demo:batch open\|fill\|close <produk\|id>`. `open` menambah batch baru dari seed (tidak menyentuh batch lama), `fill` membeli sisa kuota lewat jalur join asli, `close` memajukan deadline lalu menjalankan penutup asli. Menolak jalan di luar local/testing. **Selesai**: 5 test, termasuk guard produksi | - | batch bisa dibuka, diisi, ditutup dari terminal tanpa `migrate:fresh` |
| U.2 | **[A]** Perbaiki `integration_test/app_test.dart` agar tidak bergantung pada kuota seed: `demo:batch open beras --quota=5` dulu, e2e mencari kartu "0 dari 5 kg" lalu ikut batch itu. **Selesai dan terbukti di HP asli**: e2e hijau (14 tangkapan layar), mencari kartu dengan `.first` karena beberapa batch 0/5 bisa ada. Dua kegagalan ditemukan lewat HP dan diperbaiki (lebih dari satu kartu cocok; header Beranda keluar dari daftar lazy) | U.1 | e2e hijau berulang kali tanpa reset DB |
| U.3 | **[A]** Navbar 5 tab, Patungan di tengah dan menonjol: Pesanan, Dompet, **Patungan**, Asisten, Profil. Indikator bergerak, hormati reduced motion, target sentuh 44px, label aksesibilitas. `FadingBranches` dan `StatefulShellRoute` jadi 5 cabang. **Selesai**: `NauraNavBar`, 9 test baru (geometri lingkaran, reduced motion, 320px + teks 2x, semantik). Tab Asisten sementara halaman "Segera hadir" yang jujur sampai U.11/U.12. Terbukti di HP lewat e2e (navbar dan gelembung terlihat di tangkapan layar) | - | pindah tab halus, test drawn-opacity untuk 5 tab |
| U.4 | **[A]** Katalog v0 sebagai segmen "Patungan / Katalog" di layar Patungan: barang unik dari patungan yang ada, harga normal vs harga patungan. Tanpa harga pasar luar. **Selesai di kode**: `buildCatalog` (gabung batch bernama sama, yang bisa diikuti dulu), `CatalogSection` + `CatalogRow`, pengalih `SegmentedButton`; pencarian memfilter nama dan penjual; kosong, tidak ditemukan, memuat, galat ada; barang tanpa batch terbuka tidak bisa diketuk. 17 test baru (6 unit, 11 widget, termasuk 320px). Jarak kuota dan sisa waktu di kartu Patungan ikut diperbaiki. **Belum dilihat di HP** | - | daftar dan pencarian benar-benar memfilter; kondisi kosong, memuat, galat ada |
| U.5 | **[A]** Profil v1: avatar inisial (bukan foto karangan), tiga kotak angka dari data nyata (patungan diikuti, total hemat = selisih harga normal dan patungan, saldo), baris menu, layar ubah profil. Mode gelap **tidak** di v1 | - | angka sama dengan hitungan server. **Selesai dan terbukti di HP** (e2e 12 sampai 14). Penyimpangan: angka dihitung di app dari `me/participations`, tanpa endpoint server baru. Ubah nama dan RT bebas kapan saja (belum ada verifikasi RT, keputusan kebijakan untuk Captain) |
| U.6 | **[A]** Ukur kehalusan: frame time di profile mode di HP asli (DevTools timeline atau `flutter drive --profile` dengan `traceAction`), lalu perbaiki yang jank | U.3 | ada angka terukur, bukan kesan |
| U.7 | **[D]** Captain memutuskan: (a) lanjutan "dompet mungkin bisa ditambahin ..." (kalimatnya terpotong), (b) aturan COD: batas total COD belum lunas per warga dan sanksi tidak datang, (c) penyedia bayar | - | jawaban tertulis di `rancangan.md` bagian 11 |
| U.8 | **[S][A]** Metode bayar per ikut patungan: `payment_method` (`wallet`, `cod`) di `participations`; COD hanya untuk ambil di posko dan dibatasi sesuai U.7. Antarmuka `PaymentGateway` + versi palsu untuk test. Layar pilih metode hanya menampilkan yang benar-benar jalan; QRIS/VA baru muncul setelah akun sandbox ada (5.1) | U.7 | test: COD melewati batas = 422; ikut dengan COD tidak memotong dompet dan tercatat |
| U.9 | **[A]** Peta penuh dengan panel geser ala Grab dan tombol "Buka di aplikasi peta" (`geo:`), memakai `NauraMap` dan pelacakan dari Fase 3 | 3.12, 3.18, screenshot desain | marker driver bergerak di HP; tombol membuka aplikasi peta |
| U.10 | **[S]** `demo:drive <delivery>`: simulator driver yang menggerakkan titik di sepanjang rute OSRM, supaya peta bisa diuji tanpa driver asli. Hanya local/testing | 3.4, 3.6 | marker di HP warga bergerak dari awal sampai tujuan |
| U.11 | **[S]** `POST /ai/chat`: server memanggil Claude (id model dari env, kunci hanya di server). Tool **baca** (cari barang, patungan terbuka, bandingkan harga) dijawab dari data kita saja; tool tulis hanya membuat `approvals` (5.5). Rate limit per user, log. Pakai skill `claude-api` | 2.4, kunci API dari Captain | test `Http::fake`: jawaban memakai data nyata, melewati rate limit = 429 |
| U.12 | **[A]** Tab Asisten: balasan mengalir, kondisi memuat dan galat, chip menuju patungan yang dirujuk. Jelas berlabel AI; tanpa ikon sparkle atau orb | U.3, U.11 | pertanyaan bebas dijawab, bukan teks tetap |
| U.13 | **[A]** Navbar menurut peran: mitra, penjual, dan admin tidak lagi mendapat shell warga | 1.15 | tiap peran melihat tab-nya sendiri |

**Urutan:** U.1, U.2, U.3, U.5 (selesai dan terbukti di HP), U.4 (selesai di kode, tunggu dilihat di HP), lalu U.6. U.7 dijawab Captain sambil jalan.
U.8, U.11, U.12 menunggu U.7 dan kunci API. U.9, U.10, U.13 mengikuti Fase 2 dan 3.

---

## Fase 2: Persetujuan + penjual + admin  (ukuran L)

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 2.1 | **[S]** Tabel `products` (milik penjual), `patungans.product_id`; CRUD `/seller/products` dengan policy | 1.5 | test: warga ke endpoint penjual = 403 |
| 2.2 | **[S]** Upload foto ke disk privat + URL bertanda tangan sementara (dipakai ulang untuk bukti antar dan KTP) | 1.5 | foto tidak bisa diakses tanpa URL bertanda tangan |
| 2.3 | **[S]** `POST patungan` (warga membuka patungan): validasi produk, target, `closes_at` wajar, RT milik user | 2.1 | test validasi dan 403 untuk peran lain |
| 2.4 | **[S]** `approvals` (`agent`, `action_type`, `payload`, `assignee_id`, `status`) + registri aksi (`close_patungan`, `create_delivery`, `set_price`) + `POST approvals/{id}/decide`. Aksi dijalankan **job di server**, tercatat di `audit_logs` | 1.10 | test: setuju = aksi jalan tepat satu kali; tolak = tidak ada efek; peran salah = 403; setuju dua kali = tetap satu kali |
| 2.5 | **[S]** `GET approvals` sesuai peran dan penerima | 2.4 | warga hanya melihat usulan untuk dirinya |
| 2.6 | **[S]** Panel admin Filament: User, RT, Patungan, Approval; perintah artisan membuat admin pertama | 2.4 | admin bisa login web dan menyetujui usulan |
| 2.7 | **[A]** Gerbang Persetujuan nyata (`features/approval/`): daftar, setuju, tolak | 2.5 | ACC di app benar-benar mengubah data di server |
| 2.8 | **[A]** Peran penjual (`features/penjual/`): katalog barang (tambah/ubah, foto), pesanan masuk | 2.1, 2.2 | barang baru muncul di katalog patungan |
| 2.9 | **[A]** Warga membuka patungan (form) | 2.3 | patungan baru muncul di katalog warga lain di RT yang sama |
| 2.10 | **[T]** Uji alur penuh: penjual pasang barang, warga buka patungan, dua warga ikut, usulan tutup disetujui | semua di atas | status berubah di semua perangkat |

---

## Fase 3: Mitra antar + peta  (ukuran L)

### Server

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 3.1 | **[S]** `driver_profiles` + pendaftaran driver (data kendaraan, foto KTP ke disk privat); admin memverifikasi di Filament (`verified_at`). Endpoint driver hanya untuk yang terverifikasi | 2.2, 2.6 | test: driver belum diverifikasi = 403 |
| 3.2 | **[S]** Alamat warga dengan koordinat (`PUT me/address` lat/lng dari pin peta); koordinat posko di `rts` | 1.5 | koordinat tersimpan dan divalidasi (rentang Indonesia) |
| 3.3 | **[S]** `deliveries` + `delivery_stops`; dibuat oleh aksi persetujuan `create_delivery` dari patungan `fulfilled`. Mode posko = satu titik; mode rumah = satu titik per warga | 2.4, 3.2 | test: patungan 3 warga menghasilkan delivery dengan jumlah titik benar |
| 3.4 | **[S]** `RoutingService` (interface) + implementasi OSRM (`OSRM_URL` di env) + versi palsu untuk test. `GET deliveries/{id}/route`: polyline, jarak, ETA, urutan titik (`trip`), di-cache | 3.3 | test dengan `Http::fake`; rute di-cache |
| 3.5 | **[O]** Jalankan OSRM lokal lewat docker memakai ekstrak OSM Indonesia; dokumentasikan langkahnya | - | `curl` rute antar dua titik di area RT 05 (Kel. Tegallega) berhasil |
| 3.6 | **[S]** Endpoint driver: online/offline, `POST driver/location` (validasi, throttle, simpan `location_pings`, perbarui `last_*`), papan job, **accept atomik** (`UPDATE ... WHERE driver_id IS NULL`), tolak, mesin status job (transisi tidak sah = 422) | 3.1, 3.3 | test: dua driver accept bersamaan = satu 200 satu 409; lompat status = 422 |
| 3.7 | **[S]** Titik antar: `arrive`, `handover` (cek kode 4 digit warga atau foto bukti), `cod` (catat tunai) | 3.6, 2.2 | test: kode salah ditolak |
| 3.8 | **[S]** Pendapatan driver (ledger), tunai yang harus disetor, `remittances` (driver mengajukan, admin mengonfirmasi di Filament) | 3.7 | test: setoran terkonfirmasi menolkan tunai terutang |
| 3.9 | **[S]** `GET deliveries/{id}/track` untuk warga (posisi terakhir, status, ETA); hanya untuk pemilik participation | 3.6 | test: user lain = 403 |
| 3.10 | **[S]** Scheduler hapus `location_pings` lebih dari 30 hari | 3.6 | test dengan waktu palsu |

### App

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 3.11 | **[A]** Tambah paket `flutter_map`, `latlong2`, `geolocator`, `url_launcher`, `image_picker`; izin Android (lokasi halus/kasar, foreground service, notifikasi) dan iOS (`Info.plist`) | - | `flutter build apk --debug` sukses |
| 3.12 | **[A]** `NauraMap` di `core/`: URL tile dari konfigurasi, `userAgentPackageName`, marker, polyline | 3.11 | test widget; peta tampil di perangkat |
| 3.13 | **[A]** `LocationService` (interface + implementasi geolocator + versi palsu): aliran lokasi, notifikasi foreground, antrean ping yang gagal | 3.11 | test dengan versi palsu; lokasi tetap terkirim saat layar mati (diuji di 3.19) |
| 3.14 | **[A]** Pin rumah di peta saat daftar dan di Profil | 3.12, 3.2 | koordinat tersimpan di server |
| 3.15 | **[A]** Driver: daftar jadi mitra (form + foto KTP), status verifikasi, Beranda dengan toggle Online, papan job, detail job (peta mini, jarak, upah), terima | 3.6, 3.12 | driver terverifikasi bisa menerima job |
| 3.16 | **[A]** Alur antar driver: ke penjual, ambil, daftar titik berurutan, di tiap titik Sampai, serah terima (kode/foto), tagih tunai, selesai; tombol Navigasi membuka aplikasi peta lewat `geo:` | 3.15, 3.7, 3.13 | satu job penuh selesai di perangkat |
| 3.17 | **[A]** Pendapatan dan setoran tunai (`features/driver/`) | 3.8 | angka sama dengan server |
| 3.18 | **[A]** Pelacakan warga (`features/tracking/`): peta, marker driver, ETA, linimasa status; polling 5 detik yang berhenti saat layar ditinggalkan | 3.9, 3.12 | marker bergerak di HP warga saat driver berjalan |
| 3.19 | **[T]** Uji lapangan di HP asli: satu job 3 titik, layar mati 10 menit, jaringan putus-nyambung | semua di atas | lokasi tidak terputus, bukti foto tersimpan, setoran tercatat |

---

## Fase 4: Realtime + dispatch otomatis  (ukuran M-L)

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 4.1 | **[S]** `PushSender` (interface) + FCM HTTP v1 lewat `google/auth` + `Http::` (paket Kreait gagal di Laravel 13); simpan token perangkat | 1.5 | test dengan `Http::fake` |
| 4.2 | **[D]** Captain membuat project Firebase dan memberi file konfigurasinya (`google-services.json`, kunci service account). Jangan di-commit | - | file tersedia lokal, masuk `.gitignore` |
| 4.3 | **[A]** `firebase_core` + `firebase_messaging`: izin notifikasi, kirim token ke server, ketukan notifikasi membuka layar yang tepat | 4.1, 4.2 | notifikasi uji tiba di HP dan membuka layar benar |
| 4.4 | **[S]** Notifikasi peristiwa: patungan hampir penuh, ditutup, driver berangkat, driver tiba | 4.1 | test dengan `PushSender` palsu |
| 4.5 | **[S]** Dispatch otomatis: job mencari driver online terdekat (Haversine, `last_seen_at` < 60 detik, tidak sedang antar), tabel `delivery_offers` dengan `expires_at`, job kedaluwarsa menawarkan ke driver berikutnya, habis = kembali ke papan + beri tahu admin | 4.4, 3.6 | test dengan waktu palsu: abai tawaran pindah ke driver kedua |
| 4.6 | **[A]** Layar tawaran driver (hitung mundur dari `expires_at` server), terima/tolak, tangani tawaran yang sudah kedaluwarsa (409) | 4.5, 4.3 | tawaran muncul dan kedaluwarsa dengan benar |
| 4.7 | **[S]** Reverb: channel privat `delivery.{id}` (otorisasi: peserta dan driver), siarkan posisi driver (dibatasi frekuensinya) | 3.9 | test otorisasi channel |
| 4.8 | **[A]** Klien websocket menggantikan polling, polling tetap jadi cadangan saat putus. Paket klien dipilih dan **diverifikasi dulu** (dry-run) | 4.7 | marker bergerak tanpa polling; putus lalu pulih tanpa crash |
| 4.9 | **[S][A]** Rating driver dan komentar setelah selesai; rata-rata di profil driver | 3.7 | test: hanya peserta job yang boleh menilai, sekali per job |
| 4.10 | **[T]** Dua driver, satu job: yang pertama mengabaikan tawaran | semua di atas | tawaran pindah otomatis dalam 30 detik |

---

## Fase 5: Uang nyata + AI + rilis  (ukuran L)

| ID | Tugas | Butuh | Selesai kalau |
|---|---|---|---|
| 5.1 | **[D]** Pilih penyedia bayar (Midtrans atau Xendit), buat akun sandbox | 0.1 | kunci sandbox ada di env lokal |
| 5.2 | **[S]** `payments` + top-up dompet (QRIS/VA), webhook dengan **verifikasi tanda tangan** dan idempotensi | 5.1, 1.8 | test: webhook palsu ditolak; webhook ganda = kredit sekali |
| 5.3 | **[A]** Layar top-up (tampilkan QRIS/VA, status pembayaran) | 5.2 | top-up sandbox masuk ke saldo |
| 5.4 | **[S]** Dana ditahan sampai barang diterima, lalu dilepas ke penjual (`payouts`, pencairan manual oleh admin dulu); batal = refund | 5.2, 3.7 | test: urutan entri ledger benar untuk sukses dan batal |
| 5.5 | **[S]** `AgentService`: memanggil Claude (id model dari env), tool-nya hanya **membuat `approvals`**, rate limit per user, log. Pakai skill `claude-api` saat mengerjakan | 2.4 | test dengan `Http::fake`: agen tidak pernah mengubah data langsung |
| 5.6 | **[A]** Chat AI nyata (`features/ai_chat/`): loading, error, chip menuju Gerbang Persetujuan | 5.5 | pertanyaan bebas dijawab, bukan teks tetap |
| 5.7 | **[S]** Hardening: CORS dipersempit, HTTPS, header keamanan, `DELETE me` (hapus akun dan data), Sentry, backup harian, halaman kebijakan privasi (syarat Play Store) | - | daftar periksa lolos di staging |
| 5.8 | **[A]** Sentry di app, ikon dan splash NAURA dari aset RN, versi dan build number, keystore rilis disimpan Captain (jangan di repo) | 0.6 | `flutter build appbundle` sukses |
| 5.9 | **[O]** Deploy: VPS (nginx + php-fpm), worker antrean, cron scheduler, PostgreSQL, OSRM, Reverb; env produksi | 5.7 | `GET /up` produksi hijau |
| 5.10 | **[T]** Pilot satu RT: 10-20 warga, 1-2 driver, satu siklus patungan penuh | 5.9, 5.8 | satu siklus selesai tanpa intervensi manual di database |
| 5.11 | **[D]** Rilis internal testing Play Console, kumpulkan masukan | 5.10 | build terpasang di HP penguji |

---

## Urutan 10 tugas pertama

1. 0.1 jawab keputusan #1-#3
2. 0.2 + 0.3 + 0.4 (server rapi dan aman)
3. 0.5 + 0.6 + 0.7 (app rapi, ID final, foto produk)
4. 0.8 file CI
5. 1.1 `users` berbasis HP
6. 1.3 + 1.4 Sanctum dan OTP
7. 1.5 rute `/api/v1` dan `me`
8. 1.6 deadline yang bekerja
9. 1.7 + 1.8 + 1.9 join tercatat dan dompet
10. 1.12 sampai 1.14 login di app

Setelah no. 10, warga sudah bisa masuk dan ikut patungan sebagai dirinya.
Sisanya mengikuti tabel di atas.

---

## Yang jangan dikerjakan dulu

- Navigasi belok-demi-belok buatan sendiri (pakai tombol buka aplikasi peta).
- Chat dalam app (mulai dari telepon/WhatsApp lewat `url_launcher`).
- Geocoding/pencarian alamat (pakai pin di peta).
- iOS (butuh macOS atau CI macOS dan akun Apple Developer); Android dulu.
- Admin di app mobile (cukup web Filament).
- Redis/Horizon (antrean `database` cukup sampai beban naik).
