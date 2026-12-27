# NAURA: audit dan rancangan

Tanggal: 2026-12-27. Dasar: prototype React Native (`../Naura`), scaffold
Flutter + Laravel di repo ini, dan hasil dry-run paket di mesin ini.

Tag keyakinan: **[VERIFIED]** sudah dicek di mesin ini (dry-run paket, test,
curl). **[LIKELY]** dari pengetahuan umum, cek ulang di dokumentasi resminya.
**[GUESS]** belum ada bukti.

---

## 1. Produk yang dirancang

NAURA = patungan sembako satu RT. Alurnya (dari prototype):

```
Penjual pasang barang grosir
  -> Warga buka / ikut patungan (qty), sampai kuota penuh atau deadline
  -> Agen AI mengusulkan aksi (tutup patungan, tugaskan kurir, atur harga)
  -> Manusia menyetujui (Gerbang Persetujuan)
  -> Mitra Antar ambil barang dari penjual, antar ke RT / warga, foto bukti
  -> Warga terima. Uang: dompet, atau tunai yang disetor kurir
```

Empat peran: **warga, mitra antar (driver), penjual, admin**. Aplikasi mobile
memakai satu app untuk semua peran, tampilan mengikuti peran dari server.

Asumsi yang gue pakai sampai lo koreksi (lihat bagian 9): pengantaran bisa dua
bentuk, **ambil di posko RT** dan **antar ke rumah (banyak titik)**.

---

## 2. Audit

### 2.1 Scaffold baru (Flutter + Laravel)

**Must fix sebelum ada user asli**

1. **Server tidak punya konsep user.** `PatunganController::join` hanya menaikkan
   angka (`Patungan::tryJoin`), tidak mencatat siapa yang ikut. Akibatnya tidak
   mungkin ada "Pesanan saya", refund, atau dompet. Perbaikan: tabel
   `participations` yang ditulis di transaksi yang sama dengan UPDATE kuota,
   plus login (bagian 4).
2. **Patungan tidak pernah tutup.** `deadline_text` cuma teks tampilan. Join
   sesudah "Tutup Kamis 20.00" tetap diterima. Perbaikan: kolom `closes_at` dan
   `status` (open, closed, fulfilled, cancelled); `tryJoin` ditambah
   `AND status = 'open' AND closes_at > now()`; scheduler menutup yang lewat.
3. **`APP_DEBUG=true`** di `server/.env` dan `server/.env.example`. Kalau
   di-deploy tanpa diganti, halaman error membocorkan stack trace dan isi env.
   Perbaikan: contoh env produksi dengan `APP_DEBUG=false`, ganti
   `APP_NAME=Laravel`.
4. **Tidak ada rate limit** di rute API (grep `throttle` kosong). Join, dan
   nanti OTP, bisa di-spam. Perbaikan: `throttle` di grup rute; OTP ketat
   (mis. 5 per menit per nomor dan per IP).
5. **Tabel `users` masih email + password** bawaan template, sedangkan NAURA
   login dengan nomor HP + OTP. Perbaikan: migrasi `phone` (unik), `role`,
   `password` dan `email` dihapus atau nullable.

**Should fix**

6. **ID aplikasi** `com.naura.naura_mobile` (Android) dan `com.naura.nauraMobile`
   (iOS) beda satu sama lain dan jelek. ID tidak bisa diganti setelah rilis ke
   store. Pilih satu (mis. `com.naura.app`) sebelum build rilis pertama.
7. **Belum ada izin lokasi** (Android `ACCESS_FINE_LOCATION`, foreground
   service; iOS `NSLocation...UsageDescription`) dan belum ada konfigurasi ATS
   iOS. Dua-duanya syarat fitur peta.
8. **Nol commit, tidak ada CI.** Seluruh scaffold belum punya riwayat git.
   Commit sepenuhnya urusan Captain; Claude tidak menjalankan git.
9. **Kontrak JSON dijaga dua test tulisan tangan** (Laravel dan Flutter).
   Bisa drift diam-diam. Cukup untuk sekarang; pertimbangkan OpenAPI kalau
   endpoint sudah banyak.
10. **Sisa template Laravel:** `server/AGENTS.md` dan `server/CLAUDE.md`
    (instruksi install Boost lewat `curl | bash`), `package.json` + Vite,
    `routes/web.php` halaman welcome, README bawaan. Hapus yang tidak dipakai.
11. **Retry Riverpod** dimatikan hanya di `patunganListProvider`. Buat satu
    kebijakan global di `ProviderScope(retry: ...)`.
12. **Sumber desain tidak ada.** Figma tidak terbaca (akun yang terhubung ke
    Claude tidak punya akses). Prototype RN satu-satunya referensi; foto produk
    belum disalin ke `app/assets`.

**Nice to have:** SQLite diganti PostgreSQL untuk produksi (UPDATE atomik kuota
tetap benar di semua database).

### 2.2 Temuan prototype RN yang masih berlaku untuk Flutter

| Temuan RN | Status di Flutter | Penanganan |
|---|---|---|
| Kuota bisa lewat, harga tampil bohong | Beres + ada test | - |
| Link id salah menampilkan Beras | Beres + ada test | - |
| Double-tap = join dua kali | Beres + ada test | tambah `idempotency_key` (Fase 1) |
| Login/OTP palsu | Belum dibuat | Fase 1 |
| Tombol "Ganti Peran" untuk semua user | Tidak dibawa | peran dari server |
| ACC persetujuan tidak mengubah apa pun | Belum dibuat | Fase 2, aksi dijalankan server |
| Chat AI selalu jawab kalimat sama | Belum dibuat | Fase 5, lewat server |
| Nama "Bu Rismay" hardcoded | Belum dibuat | Fase 1, dari profil login |
| Tombol tanpa aksi ("Lacak kurir", dll.) | Tidak dibawa | jangan buat tombol sebelum fiturnya ada |
| Dependency nganggur | Beres | app baru hanya berisi yang dipakai |
| Tombol ikon tanpa label aksesibilitas | Sebagian | semua `IconButton` wajib `tooltip` |

---

## 3. Arsitektur target

```
 HP Warga / Mitra / Penjual (Flutter)
        |  HTTPS + JSON  (Bearer token Sanctum)
        v
 Laravel API  ---- PostgreSQL (nanti + PostGIS)
   |   |   |
   |   |   +-- Queue worker (job: tutup patungan, tawarkan kurir, kirim push)
   |   +------ Scheduler (deadline, offer timeout)
   +---------- Layanan luar: OTP (WA/SMS), FCM push, Midtrans/Xendit,
               routing (OSRM self-host), Claude API (agen AI)

 Admin (web, Filament di Laravel yang sama)
```

Aturan yang dijaga:

- **Server yang menentukan** (kuota, harga, status, siapa boleh apa). App hanya
  menampilkan dan membatasi UI.
- **Kunci layanan luar tidak pernah masuk app.** App tidak memanggil Claude,
  routing, atau payment langsung; selalu lewat Laravel.
- **Satu endpoint satu tujuan, versi di URL** (`/api/v1/...`) begitu app pertama
  dirilis ke store (app lama tidak bisa dipaksa update).

---

## 4. Autentikasi dan peran

**Pelanggan, driver, penjual: nomor HP + OTP.** Laravel Sanctum
(`laravel/sanctum` 4.5.0, dry-run lolos di Laravel 13 [VERIFIED]).

- `POST /api/v1/auth/otp/request` (phone) lalu `POST .../otp/verify`
  (phone, code) mengembalikan token. Kode 6 digit disimpan **hash**, kedaluwarsa
  5 menit, maksimal 5 percobaan, rate limit per nomor dan IP.
- Pengiriman OTP lewat WhatsApp atau SMS (pilih penyedia, bagian 9). Di
  `APP_ENV=local` boleh kode tetap, **tidak boleh** ada di produksi (cek
  environment di kode, ada test-nya).
- Token disimpan di `flutter_secure_storage` 11.2.0 [VERIFIED resolve], bukan
  SharedPreferences.
- Peran: kolom `users.role` (enum) dan Policy per model. Cek peran di server
  untuk **setiap** aksi. Mitra antar baru aktif setelah admin memverifikasi
  (`driver_profiles.verified_at`).

**Admin:** login web (email + password + 2FA) lewat Filament, bukan lewat app
mobile.

### Soal "autentikasi ke OpenStreetMap"

Tile OSM **tidak butuh login atau API key**. OAuth2 OSM hanya untuk
menulis/mengedit data peta OSM, NAURA tidak butuh itu. Yang diwajibkan OSM
adalah **kebijakan pemakaian** [LIKELY; cek `operations.osmfoundation.org/policies/tiles`]:
identitas aplikasi (User-Agent / `userAgentPackageName`), tidak boleh memuat
massal, dan server tile publik bukan untuk app produksi yang ramai.

Jadi "autentikasi" yang nyata untuk fitur driver:

1. **Driver masuk ke NAURA** (OTP + role `mitra_antar` + terverifikasi admin).
2. **Server NAURA yang memegang kunci** penyedia peta/routing kalau nanti pakai
   penyedia berbayar. App tidak menyimpan kunci apa pun.

---

## 5. Peta, lokasi, dan routing (OpenStreetMap)

Paket (semua lolos dry-run di Flutter 3.50.2 [VERIFIED]):

| Kebutuhan | Paket |
|---|---|
| Menggambar peta, marker, garis rute | `flutter_map` 8.4.0 + `latlong2` 0.10.1 |
| Lokasi perangkat | `geolocator` 14.2.0 |
| Buka navigasi eksternal, telepon, WhatsApp | `url_launcher` 6.3.3 |
| Foto bukti antar | `image_picker` 1.2.4 |
| Push notification | `firebase_core` 5.3.0 + `firebase_messaging` 17.2.0 |

Keputusan desain:

- **Tile:** URL tile dijadikan konfigurasi (`--dart-define` / config server),
  default OSM publik untuk dev. Produksi: penyedia tile dengan key atau
  self-host. Ganti tanpa ubah kode fitur.
- **Routing dilakukan di server**, bukan di app. `GET /api/v1/deliveries/{id}/route`
  mengembalikan polyline + jarak + ETA, di-cache. Mesin: **OSRM self-host**
  (docker, ekstrak Indonesia dari Geofabrik) untuk rute dan urutan banyak titik
  (layanan `trip`) [LIKELY]. Server OSRM publik hanya demo, jangan dipakai
  produksi.
- **Geocoding dihindari.** Nominatim publik dibatasi sekitar 1 request per
  detik dan tanpa autocomplete [LIKELY]. Alamat warga dan posko diambil dengan
  **pin di peta** saat daftar, jadi koordinatnya langsung disimpan (lat, lng).
- **Navigasi belok-demi-belok tidak dibangun sendiri.** App menampilkan peta,
  rute, dan ETA; tombol "Navigasi" membuka aplikasi peta di HP lewat intent
  `geo:`. Membangun turn-by-turn sendiri = proyek tersendiri.
- **Lokasi driver:** hanya saat status Online. Android butuh foreground service
  (notifikasi tetap) agar tetap jalan saat layar mati; iOS butuh izin "Always"
  dan background mode [LIKELY, cek dokumentasi `geolocator`]. Ping dikirim tiap
  5-10 detik saat bergerak, jarang saat diam; ping gagal diantre lokal lalu
  dikirim ulang.
- **Privasi lokasi:** posisi driver hanya terlihat oleh warga yang pesanannya
  sedang diantar; titik riwayat dihapus setelah 30 hari (angka usulan).

---

## 6. Fitur per peran (setara aplikasi ojol, disesuaikan ke NAURA)

### 6.1 Mitra Antar (driver)

| Fitur | Perilaku |
|---|---|
| Toggle Online/Offline | Online memulai pelacakan lokasi dan membuat driver bisa ditawari job |
| Tawaran job | Kartu dengan peta mini, jumlah titik, jarak, upah; terima/tolak dalam 30 detik, lewat batas = ditawarkan ke driver berikutnya |
| Papan job (Fase 3) | Daftar job terbuka di sekitar; admin atau Agen Operasional bisa menugaskan manual |
| Ambil barang | Rute ke penjual, tombol "Navigasi", konfirmasi ambil (foto/QR) |
| Antar banyak titik | Urutan titik dari OSRM `trip`; di tiap titik: Sampai, serah terima (kode 4 digit dari warga atau foto), tagih tunai bila COD |
| Bukti antar | Foto + waktu + koordinat tersimpan |
| Pendapatan | Per job, per hari, riwayat; tunai yang harus disetor ditampilkan terpisah |
| Setoran tunai | Driver mengajukan setoran, admin mengonfirmasi, saldo tunai kembali nol |
| Status job | `offered -> accepted -> to_seller -> picked_up -> delivering -> completed` (+ `cancelled`) |

### 6.2 Warga

| Fitur | Perilaku |
|---|---|
| Daftar + pin lokasi rumah | OTP, pilih RT, pin di peta |
| Katalog + ikut patungan | Sudah ada; ditambah pencarian, tampilan grid/list |
| Buka patungan baru | Pilih barang penjual, target, deadline |
| Pesanan saya | Status berjalan dan selesai, dari `participations` |
| Lacak antaran | Peta dengan marker driver, ETA, linimasa status (polling 5 detik di Fase 3, websocket di Fase 4) |
| Notifikasi | Patungan hampir penuh, ditutup, driver berangkat, driver tiba |
| Dompet | Saldo, riwayat, bayar, refund otomatis kalau patungan batal |
| Hubungi driver | Telepon / WhatsApp lewat `url_launcher` dulu; chat dalam app belakangan |
| Nilai driver | Bintang + catatan setelah selesai |

### 6.3 Penjual

Katalog barang (harga normal, harga grosir, minimum), pesanan masuk dari
patungan yang ditutup, tandai "siap diambil", lihat driver yang akan datang,
saldo dan pencairan.

### 6.4 Admin (web, Filament)

Antrian Persetujuan, verifikasi driver (KTP/SIM = data sensitif), kelola RT dan
posko, pantau job dan driver online di peta, sengketa dan refund, laporan.
`filament/filament` 5.12.7 lolos dry-run di Laravel 13 [VERIFIED].
Admin tidak perlu ada di app mobile.

---

## 7. Model data inti

```
users              id, phone*, name, role, rt_id, fcm_token, phone_verified_at
rts                id, name, kelurahan, posko_name, posko_lat, posko_lng
addresses          id, user_id, label, lat, lng, detail
products           id, seller_id, name, unit, normal_price, wholesale_price, min_qty
patungans          id, product_id, rt_id, opener_id, group_price, target_qty,
                   collected_qty, closes_at, status, pickup_place, pickup_at
participations     id, patungan_id, user_id, qty, amount, status, idempotency_key*
deliveries         id, patungan_id, driver_id?, status, fulfillment (posko|rumah),
                   route_polyline, eta_at, assigned_at
delivery_stops     id, delivery_id, seq, user_id, lat, lng, status, arrived_at,
                   proof_photo, handover_code, cod_amount, cod_collected_at
driver_profiles    user_id, vehicle, verified_at, is_online, last_lat, last_lng, last_seen_at
location_pings     id, driver_id, delivery_id?, lat, lng, speed, heading, recorded_at
wallets            id, user_id
wallet_entries     id, wallet_id, amount (+/-), kind, ref_type, ref_id, created_at
remittances        id, driver_id, amount, status, confirmed_by, confirmed_at
approvals          id, agent, action_type, payload (json), status, decided_by, decided_at
ratings            id, delivery_id, from_user, to_user, stars, note
audit_logs         id, actor_id, action, subject, meta (json), created_at
```

`*` = unik. Aturan penting:

- **Uang = integer rupiah**, tanpa desimal (sudah begitu di `patungans`).
- **`wallet_entries` tidak pernah di-UPDATE/DELETE.** Saldo = jumlah entri.
  Koreksi = entri baru berlawanan.
- **`participations` + UPDATE kuota dalam satu transaksi database.** Kalau
  salah satu gagal, dua-duanya batal.
- **`idempotency_key` unik** pada join dan pembayaran, supaya retry jaringan
  tidak menggandakan.

---

## 8. API (garis besar, prefix `/api/v1`)

```
auth       POST otp/request, otp/verify, logout            GET me
patungan   GET /patungan, /patungan/{id}                   POST /patungan (buka), /{id}/join
orders     GET /me/participations                          GET /deliveries/{id}, /{id}/route, /{id}/track
driver     POST /driver/online, /driver/offline, /driver/location
           GET  /driver/offers, /driver/jobs               POST /driver/jobs/{id}/accept|reject
           POST /driver/stops/{id}/arrive|handover|cod
wallet     GET /wallet, /wallet/entries                    POST /wallet/topup (Fase 5)
approvals  GET /approvals                                  POST /approvals/{id}/decide
seller     CRUD /seller/products                           POST /seller/patungan/{id}/ready
ai         POST /ai/chat                                   (Fase 5)
```

Semua selain `auth/otp/*` butuh token. Semua yang mengubah data punya policy
per peran dan test "peran lain ditolak (403)".

### Dispatch (tawaran job) dan realtime

- **Fase 3, sederhana dulu:** job muncul di papan; admin menugaskan atau driver
  mengambil. App driver dan warga melakukan **polling** tiap 5 detik. Tanpa
  websocket, tanpa Redis.
- **Fase 4, otomatis:** saat job dibuat, job queue mencari driver Online
  (`last_seen_at` < 60 detik, jarak terdekat dengan rumus Haversine; PostGIS
  kalau sudah ramai), menawarkan satu per satu dengan batas 30 detik via push
  FCM, lalu lanjut ke berikutnya atau kembali ke papan.
- **Realtime:** Laravel Reverb (`laravel/reverb` 1.15.0 lolos dry-run
  [VERIFIED]) untuk menggantikan polling. Klien websocket sisi Flutter belum
  dipilih/diverifikasi [GUESS]; polling cukup sampai ratusan pengguna aktif.
- **Push:** `kreait/laravel-firebase` dan `kreait/firebase-php` **gagal**
  di-resolve dengan Laravel 13 saat dry-run (bentrok versi Guzzle dan
  `illuminate/contracts`) [VERIFIED]. Jalur yang lolos: panggil FCM HTTP v1
  sendiri dengan `google/auth` 1.56.1 (lolos dry-run [VERIFIED]) + `Http::` Laravel,
  sekitar 40 baris. Antrean memakai driver `database` dulu; `laravel/horizon`
  5.52.0 (lolos [VERIFIED]) hanya kalau pindah ke Redis.

---

## 9. Pembayaran, AI agen, keamanan, operasional

**Pembayaran.** Fase 1-4: dompet simulasi memakai `wallet_entries` sungguhan
(ledger benar, uangnya belum nyata). Fase 5: Midtrans atau Xendit (QRIS,
VA, e-wallet) lewat `Http::` + verifikasi tanda tangan webhook + idempotensi.
Dana warga **ditahan** saat join dan baru dilepas ke penjual setelah barang
sampai; patungan batal = refund otomatis.

**Agen AI.** Server memanggil Claude (id model lewat env, bukan hardcode). Agen
hanya boleh membuat baris `approvals` (usulan), **tidak pernah** mengubah
pesanan atau uang langsung. Saat manusia menyetujui, sebuah job di server yang
menjalankan aksinya dan menulis `audit_logs`. Ini menjadikan "AI mengerjakan,
warga memutuskan" benar-benar ditegakkan. Pakai skill `claude-api` saat
implementasi.

**Keamanan dan privasi.**
- Data sensitif: nomor HP, alamat, koordinat, KTP driver. Simpan seperlunya,
  foto KTP di storage privat (bukan publik), akses hanya admin.
- Bukti antar dan foto: simpan di disk privat, URL bertanda tangan sementara.
- Hapus `location_pings` > 30 hari lewat scheduler (usulan, sesuaikan kebijakan
  privasi; UU PDP No. 27/2022 mengatur data pribadi [LIKELY]).
- `APP_DEBUG=false`, HTTPS wajib, CORS dipersempit untuk produksi.
- Semua aksi admin dan persetujuan masuk `audit_logs`.

**Kualitas.**
- CI (GitHub Actions): job Laravel (`php artisan test`) dan job Flutter
  (`flutter analyze` + `flutter test`).
- Test wajib per fitur: aturan uang/kuota, penolakan per peran (403), alur
  utama di sisi app dengan repository palsu.
- Sentry untuk app dan server; log terstruktur; backup database harian.
- **iOS:** build iOS butuh macOS. Mesin ini Linux, jadi pakai CI macOS atau
  layanan build cloud. Rilis Android dulu.

---

## 10. Roadmap

Ukuran: S = beberapa jam, M = 1-3 hari, L = 1+ minggu (kerja satu orang)
[GUESS].

| Fase | Isi | Ukuran | Selesai kalau |
|---|---|---|---|
| **0 Bersih-bersih** | File workflow CI, perbaiki temuan 3, 4, 6, 10, 11; ganti `APP_NAME`; salin aset foto. Commit dan push dikerjakan Captain, bukan Claude | S | CI hijau, `.env.example` aman |
| **1 Akun + pesanan** | Migrasi `users` (phone, role), OTP + Sanctum, profil, `participations`, `closes_at`/`status`, scheduler tutup, layar Pesanan, nama user dari profil, dompet simulasi | L | Dua HP berbeda join patungan yang sama, kuota benar, "Pesanan saya" menampilkan milik masing-masing, join setelah deadline ditolak |
| **2 Persetujuan + penjual + admin** | `approvals` nyata dan eksekusi server, Filament (approval, RT, user), katalog penjual, buka patungan oleh warga | L | ACC di admin menutup patungan di app warga |
| **3 Mitra antar + peta** | `driver_profiles`, verifikasi admin, Online/Offline, ping lokasi, `flutter_map` OSM, OSRM self-host + endpoint route, papan job + assign admin, banyak titik, bukti foto, COD + setoran, polling pelacakan | L | Driver menyelesaikan job 3 titik di HP asli, warga melihat marker bergerak, setoran tercatat |
| **4 Realtime + dispatch** | FCM, tawaran otomatis dengan timeout, Reverb menggantikan polling, rating | M-L | Tolak/abaikan tawaran otomatis pindah ke driver berikutnya |
| **5 Uang nyata + AI + rilis** | Midtrans/Xendit + webhook + refund, agen AI nyata, chat dalam app (opsional), ID app final, hardening, rilis Play Store | L | Pembayaran sandbox lolos end to end, build rilis terpasang |

Urutan sengaja: **akun dulu** (Fase 1) karena peta, dompet, dan persetujuan
semuanya bergantung pada "siapa user ini".

---

## 11. Keputusan yang dibutuhkan dari lo

Default yang gue pakai kalau tidak dijawab ada di kolom kanan.

| # | Pertanyaan | Default |
|---|---|---|
| 1 | Pengantaran: posko RT, antar rumah, atau dua-duanya? | Dua-duanya (`fulfillment`), posko dikerjakan dulu |
| 2 | Pembayaran: tunai (COD), transfer/QRIS, atau dompet dulu? | Dompet simulasi + COD, QRIS di Fase 5 |
| 3 | OTP lewat WhatsApp atau SMS, dan ada anggaran? | WhatsApp, penyedia dipilih di Fase 1 |
| 4 | Hosting? (VPS sendiri / managed) dan di mana Postgres? | VPS + Postgres terkelola |
| 5 | Peta produksi: self-host tile atau penyedia berbayar? | OSM publik untuk dev, putuskan sebelum Fase 3 selesai |
| 6 | Verifikasi driver pakai KTP/SIM? Siapa yang memeriksa? | Ya, admin memeriksa lewat Filament |
| 7 | Admin hanya di web (Filament) atau juga di app? | Hanya web |
| 8 | Siapa boleh membuka patungan baru: semua warga atau ketua RT? | Semua warga, admin bisa membatalkan |
| 9 | Target iOS ada? (butuh macOS/CI + akun Apple Developer) | Android dulu |
| 10 | Figma: bisa dibuka aksesnya? | Pakai prototype RN sebagai acuan |
