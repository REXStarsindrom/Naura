<?php

namespace App\Services;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use InvalidArgumentException;

/**
 * Penyimpanan berkas sensitif: foto barang, KTP driver, bukti antar.
 *
 * Berkas ditulis ke disk `private` (config/filesystems.php, di luar folder web) dengan nama acak
 * dari server; nama dari klien tidak pernah dipakai. Satu-satunya jalan baca adalah URL bertanda
 * tangan sementara. Tanpa tanda tangan, tanda tangan diubah, atau lewat kedaluwarsa = 403 (di
 * APP_ENV=production Laravel membalas 404, supaya keberadaan berkas tidak bocor).
 *
 * Pemakaian oleh fitur lain:
 *
 *   $path = $files->store($request->file('ktp'), 'ktp');   // simpan $path ('ktp/xxxx.jpg') di kolom DB
 *   $url  = $files->signedUrl($row->ktp_path);              // kirim ke klien yang BERHAK
 *   $files->delete($old);                                   // saat berkas diganti atau dihapus
 *
 * URL itu kapabilitas pembawa: siapa pun yang memegangnya bisa membuka berkas sampai kedaluwarsa.
 * Karena itu pemanggil yang memutuskan siapa boleh mendapat URL (cek Policy dulu), dan jangan
 * simpan atau catat URL-nya. Tanda tangan tidak terikat host, jadi tetap sah lewat IP LAN maupun domain.
 * Validasi isi berkas (tipe, ukuran) tetap tugas pemanggil sebelum store().
 */
class PrivateFileStore
{
    public const DISK = 'private';

    /**
     * Simpan berkas ke $dir (huruf, angka, `_`, `-`, boleh bersarang dengan `/`) dengan nama acak.
     *
     * @return string path relatif di disk, mis. `products/Zk3....jpg`
     *
     * @throws InvalidArgumentException bila $dir tidak aman
     */
    public function store(UploadedFile $file, string $dir): string
    {
        if (! preg_match('#^[A-Za-z0-9_-]+(/[A-Za-z0-9_-]+)*$#', $dir)) {
            throw new InvalidArgumentException("Folder berkas tidak valid: {$dir}");
        }

        // throw=true di config: kegagalan tulis melempar exception, tidak pernah mengembalikan false diam-diam.
        return Storage::disk(self::DISK)->putFile($dir, $file);
    }

    /** URL baca yang kedaluwarsa dalam $minutes menit (bawaan 10). */
    public function signedUrl(string $path, int $minutes = 10): string
    {
        return Storage::disk(self::DISK)->temporaryUrl($path, now()->addMinutes($minutes));
    }

    /** Hapus berkas; tidak ada kesalahan bila sudah tidak ada. */
    public function delete(string $path): void
    {
        Storage::disk(self::DISK)->delete($path);
    }
}
