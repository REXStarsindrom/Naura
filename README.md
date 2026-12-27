# NAURA

Patungan sembako untuk warga satu RT: warga membeli bersama dari penjual, mitra
antar mengantar. Port dari prototype React Native (`../Naura`, hanya dipakai
sebagai referensi tampilan dan alur). Peran: `warga`, `mitra_antar`, `penjual`,
`admin`.

```
app/       Flutter (Android, iOS)
server/    Laravel 13 (API + database sqlite + panel web /admin)
docs/      rancangan.md (apa dan kenapa), pengerjaan.md (daftar tugas dan ID-nya)
.github/   CI (server dan app)
```

## Arsitektur

**app/**: `lib/features/<fitur>/{domain,data,presentation}`. Arah dependensi:
`presentation -> domain <- data`. Page tidak memanggil http; page bicara ke
controller (Riverpod), controller ke interface repository, dan `data/` yang
berbicara ke server. Entity di `domain/` tidak tahu JSON.

**server/**: Laravel. Rute di `routes/api.php` (grup `/api/v1`) ditambah satu
berkas per fitur di `routes/api/*.php` yang dimuat otomatis ke grup yang sama.
Logika HTTP di `app/Http/Controllers`, aturan data di `app/Models`.

**Kontrak antar keduanya adalah JSON snake_case**, dijaga dari dua sisi: test
fitur di `server/tests/Feature` (mis. `PatunganApiTest.php`, bentuk respons) dan
`app/test/data/api_contract_test.dart` (cara app membacanya). Ubah satu, ubah
keduanya.

Aturan kuota hidup di server (`Patungan::tryJoin`, satu UPDATE atomik). App
hanya membatasi tampilan; server yang menentukan. Uang selalu bilangan bulat
rupiah. User hanya melihat patungan di RT-nya; id yang tidak dikenal atau milik
RT lain dibalas 404.

**Waktu**: JSON selalu membawa waktu dalam UTC dengan akhiran `Z`
(mis. `2026-12-28T13:00:00.000000Z`), berapa pun `APP_TIMEZONE`. App membacanya
dengan `DateTime.parse` dan menampilkannya dalam jam lokal HP.
`server/tests/Feature/TimezoneTest.php` menjaga ini.

## Prasyarat

| Alat | Versi |
|---|---|
| PHP | 8.4 atau lebih baru (dipakai: 8.5). `composer.json` menulis `^8.3`, tetapi `composer.lock` memuat Symfony 8 yang butuh PHP 8.4.1+. Ekstensi: `pdo_sqlite`, `sqlite3`, `mbstring`, `intl`, `zip`, `xml` |
| Composer | 2.x |
| Flutter | 3.50.2 stable (Dart 3.14.2), versi yang sama dipatok di CI |

## Menjalankan

### Server

```bash
cd server
composer install
cp .env.example .env
php artisan key:generate
touch database/database.sqlite          # sekali, bila belum ada
php artisan migrate --seed              # sekali; migrate:fresh --seed untuk reset (menghapus semua data)
php artisan serve --host=0.0.0.0 --port=8000
php artisan schedule:work               # terminal lain: menutup batch yang lewat deadline, tiap menit
```

`APP_TIMEZONE=Asia/Jakarta` sudah ada di `.env.example` (jam tutup batch 20.00
berarti 20.00 WIB). Tetapkan zona waktu sebelum ada data: waktu disimpan di
database apa adanya menurut zona itu, jadi mengubahnya belakangan menggeser
`closes_at` dan kolom waktu lain pada baris yang sudah ada.

### OTP development

Login memakai OTP lewat nomor HP. Untuk pengembangan, isi `OTP_FIXED_CODE=123456`
di `server/.env`; kode itu hanya berlaku bila `APP_ENV` adalah `local` atau
`testing`, dan diabaikan di lingkungan lain. `.env.example` membiarkannya
kosong. Tanpa kode tetap, kode acak ditulis ke `storage/logs/laravel.log`
(`LogOtpSender`, hanya selain produksi). Di produksi pengirim OTP belum
dikonfigurasi (server menolak membuatnya), jadi login OTP belum bisa dipakai di sana.

### App

```bash
cd app
flutter pub get
flutter run                              # emulator Android: server di http://10.0.2.2:8000
flutter run --dart-define=API_URL=http://<IP-LAN-komputer>:8000   # HP asli
```

Opsi lain lewat `--dart-define`: `MAP_TILE_URL` dan `MAP_ATTRIBUTION` untuk
mengganti tile peta (bawaan: tile publik OpenStreetMap, hanya untuk
pengembangan). Teks bawaan Material (tooltip, pemilih tanggal) berbahasa
Indonesia lewat `lib/app/app.dart`.

### Panel admin

Panel web Filament di `/admin`. Buat admin pertama:

```bash
cd server
php artisan admin:create 0812-3456-7890 "Nama Admin"    # kata sandi ditanya, min. 8 karakter
```

### Perintah artisan lain

```bash
php artisan patungan:close-expired       # tutup batch lewat deadline: penuh = fulfilled, kurang = batal + refund (dijadwalkan tiap menit)
php artisan cod:block 0812-3456-7890     # larang warga memakai bayar tunai (COD)
php artisan cod:unblock 0812-3456-7890
```

## Demo batch

Hanya `APP_ENV` local atau testing; tidak mereset database.

```bash
cd server
php artisan demo:batch open beras        # batch baru beras-N, kuota 0 (--quota=5 --days=1 untuk uji cepat)
php artisan demo:batch fill beras-2      # tetangga demo membeli sisa kuota lewat jalur join asli
php artisan demo:batch close beras-2     # tutup sekarang: penuh = fulfilled, kurang = batal + refund
```

## Endpoint v1

Semua di bawah `/api/v1`. Kolom akses: `publik` tanpa token; `token` = header
`Authorization: Bearer <token>` dari `auth/otp/verify` (Sanctum); `driver` =
peran `mitra_antar` yang profilnya sudah diverifikasi admin (selain itu 403
`forbidden` atau `driver_not_verified`). Pembatasan peran lain (mis. penjual)
dijaga server lewat Policy atau FormRequest; rinciannya ada di kodenya. Galat
memakai JSON `{"error": "<kode>"}` atau bentuk validasi Laravel.

| Metode | Path | Akses | Keterangan |
|---|---|---|---|
| POST | `/auth/otp/request` | publik | Minta OTP ke nomor HP |
| POST | `/auth/otp/verify` | publik | Tukar OTP dengan token dan data user |
| GET | `/me` | token | Profil sendiri |
| PATCH | `/me` | token | Ubah profil |
| DELETE | `/me` | token | Hapus akun sendiri |
| POST | `/logout` | token | Cabut token ini |
| GET | `/rts` | token | Daftar RT |
| GET | `/me/address` | token | Alamat rumah |
| PUT | `/me/address` | token | Simpan alamat dari pin peta (harus di Indonesia) |
| GET | `/me/participations` | token | Patungan yang diikuti |
| GET | `/me/deliveries` | token | Pengantaran dari patungan yang diikuti |
| GET | `/patungan` | token | Daftar patungan di RT user |
| GET | `/patungan/{id}` | token | Detail satu patungan |
| POST | `/patungan` | token (warga) | Buka patungan dari barang penjual; header `Idempotency-Key` wajib |
| POST | `/patungan/{id}/join` | token | Ikut patungan; header `Idempotency-Key` wajib (8 sampai 64 karakter) |
| GET | `/patungan/{id}/payment-options` | token | Metode bayar yang tersedia untuk qty tertentu |
| GET | `/wallet` | token | Saldo |
| GET | `/wallet/entries` | token | Riwayat mutasi saldo |
| POST | `/wallet/topup` | token | Top-up simulasi; hanya local dan testing, selain itu 404 |
| POST | `/wallet/topup-intent` | token | Buat tagihan top-up lewat gateway; saldo naik setelah webhook paid |
| POST | `/payments/webhook` | publik | Webhook gateway; dijaga tanda tangan, bukan token |
| GET | `/products` | token | Barang aktif dari semua penjual |
| GET, POST | `/seller/products` | token (penjual) | Daftar dan buat barang milik penjual; POST wajib header `Idempotency-Key` |
| GET, PUT/PATCH, DELETE | `/seller/products/{product}` | token (penjual) | Lihat, ubah, hapus barang (yang pernah dipakai patungan tidak dihapus, nonaktifkan saja) |
| POST | `/seller/products/{product}/photo` | token (penjual) | Ganti foto barang (multipart, field `photo`) |
| GET | `/seller/orders` | token (penjual) | Pesanan masuk |
| GET | `/approvals` | token | Usulan yang ditugaskan ke user, yang menunggu di atas (admin: semua) |
| POST | `/approvals/{approval}/decide` | token | Setujui atau tolak usulan (`decision`: `approve` atau `reject`) |
| POST | `/ai/chat` | token | Asisten AI; 503 `AI_NOT_CONFIGURED` bila `ANTHROPIC_API_KEY` kosong |
| GET | `/deliveries/{delivery}` | token | Detail pengantaran |
| GET | `/deliveries/{delivery}/route` | token | Rencana rute; 503 `routing_unavailable` bila `OSRM_URL` kosong |
| GET | `/deliveries/{delivery}/track` | token | Posisi driver, status, dan ETA untuk peserta |
| GET | `/driver/registration` | token | Status pendaftaran mitra antar: none, pending, verified |
| POST | `/driver/register` | token | Daftar jadi mitra antar (multipart) |
| GET | `/driver/profile` | driver | Profil driver |
| POST | `/driver/online`, `/driver/offline` | driver | Buka atau tutup status online (offline ditolak saat ada job aktif) |
| POST | `/driver/location` | driver | Ping lokasi (hanya saat online) |
| GET | `/driver/jobs`, `/driver/jobs/mine`, `/driver/jobs/{delivery}` | driver | Papan job, job milik sendiri, detail job |
| POST | `/driver/jobs/{delivery}/accept`, `/reject`, `/pickup` | driver | Terima, tolak, dan ambil barang |
| POST | `/driver/stops/{stop}/arrive`, `/handover`, `/cod` | driver | Tiba di titik, serah terima (kode 4 digit atau foto), catat tunai COD |
| GET | `/driver/earnings` | driver | Upah dan tunai terutang |
| GET, POST | `/driver/remittances` | driver | Riwayat dan pengajuan setoran tunai (admin yang mengonfirmasi) |

Di luar `/api/v1`: `GET /up` (health check) dan `GET /kebijakan-privasi`.
Daftar yang selalu mutakhir: `cd server && php artisan route:list --path=api/v1`.

## Test

```bash
(cd server && php artisan test)
(cd app && flutter analyze && flutter test)
```

Test server memakai sqlite `:memory:` (`RefreshDatabase`), jadi database
pengembangan tidak tersentuh. `app/test/data/live_server_test.dart` dilewati
kecuali diberi `--dart-define=LIVE_API=...` (lihat komentar di berkasnya).

CI (`.github/workflows/ci.yml`) menjalankan dua job pada tiap push ke `main` atau
`master` dan tiap pull request: server (`composer install`, `php artisan test`,
PHP 8.5) dan app (`flutter analyze`, `flutter test`, Flutter 3.50.2).

E2E di HP asli (melawan server hidup; membuat akun uji dan ikut batch baru):

```bash
cd server && php artisan serve --port=8123 &        # OTP_FIXED_CODE=123456 di .env
php artisan demo:batch open beras --quota=5         # tiap kali sebelum e2e
adb reverse tcp:8123 tcp:8123
cd ../app && flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/app_test.dart -d <ID-HP> --dart-define=API_URL=http://127.0.0.1:8123
# Screenshot tiap langkah ada di app/build/e2e/. HyperOS/MIUI: izinkan "Install via USB" dan
# ketuk Install di HP saat dialog muncul, kalau tidak: INSTALL_FAILED_USER_RESTRICTED.
```

## Aturan repo

- **Tidak ada rahasia di repo.** `server/.env` di-ignore; hanya `server/.env.example`
  yang masuk, dengan nama variabel dan nilai kosong untuk kunci dan rahasia
  (`ANTHROPIC_API_KEY`, `PAYMENT_WEBHOOK_SECRET`, `AWS_*`). Kunci masuk lewat env
  di server saja, tidak pernah ke app atau log. Keystore dan `key.properties`
  Android juga di-ignore.
- `OTP_FIXED_CODE` hanya untuk local dan testing; kosongkan di produksi.
  `PAYMENT_PROVIDER=fake` dan `POST /wallet/topup` adalah simulasi lokal dan
  tidak boleh dipakai di produksi.
- Kolom baru di tabel yang sudah ada harus nullable atau punya default, supaya
  database berisi data tetap bisa dimigrasi.
- Perubahan uang, kuota, atau status dikerjakan dalam transaksi DB dan idempoten
  bila diulang. Setiap aksi yang dibatasi peran punya test "peran lain = 403".
- Teks UI bahasa Indonesia; kontras WCAG AA; target sentuh minimal 44 px.
