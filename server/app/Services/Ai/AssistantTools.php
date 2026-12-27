<?php

namespace App\Services\Ai;

use App\Enums\PatunganStatus;
use App\Models\Patungan;
use App\Models\User;

/**
 * Alat HANYA-BACA untuk asisten, dijawab dari data NAURA dan dibatasi RT pengguna.
 * Tidak ada alat tulis di sini: pembuatan usulan persetujuan menyusul di tugas 5.5.
 */
class AssistantTools
{
    private const LIMIT_SEARCH = 10;

    private const LIMIT_OPEN = 20;

    /** @return list<array<string, mixed>> Harus identik di setiap putaran supaya awalan permintaan tetap sama. */
    public function definitions(): array
    {
        return [
            [
                'name' => 'cari_barang',
                'description' => 'Cari barang di patungan RT pengguna menurut nama barang atau nama penjual. '
                    .'Panggil saat pengguna menanyakan atau mencari suatu barang. '
                    .'Hasil: harga normal, harga patungan, status, dan sisa kuota dari data NAURA.',
                'input_schema' => [
                    'type' => 'object',
                    'properties' => [
                        'kata_kunci' => ['type' => 'string', 'description' => 'Nama barang atau penjual, mis. "beras".'],
                    ],
                    'required' => ['kata_kunci'],
                ],
            ],
            [
                'name' => 'daftar_patungan_terbuka',
                'description' => 'Daftar patungan yang masih terbuka dan bisa diikuti di RT pengguna, yang paling cepat tutup lebih dulu. '
                    .'Panggil saat pengguna bertanya patungan apa saja yang sedang berjalan.',
                'input_schema' => ['type' => 'object', 'properties' => (object) []],
            ],
            [
                'name' => 'bandingkan_harga',
                'description' => 'Bandingkan harga normal dengan harga patungan satu patungan di RT pengguna, lengkap dengan selisih per satuan dan persennya. '
                    .'Panggil saat pengguna bertanya soal hemat atau selisih harga. Ambil patungan_id dari hasil alat lain.',
                'input_schema' => [
                    'type' => 'object',
                    'properties' => [
                        'patungan_id' => ['type' => 'string', 'description' => 'Id patungan, mis. "beras-1".'],
                    ],
                    'required' => ['patungan_id'],
                ],
            ],
        ];
    }

    /**
     * `seen` = patungan (id => nama) yang benar-benar dikembalikan, dasar chip rujukan.
     *
     * @return array{payload: array<string, mixed>, is_error: bool, seen: array<string, string>}
     */
    public function run(User $user, string $name, mixed $input): array
    {
        $input = is_array($input) ? $input : [];

        return match ($name) {
            'cari_barang' => $this->search($user, $input['kata_kunci'] ?? null),
            'daftar_patungan_terbuka' => $this->open($user),
            'bandingkan_harga' => $this->compare($user, $input['patungan_id'] ?? null),
            default => $this->error('Alat tidak dikenal.'),
        };
    }

    private function search(User $user, mixed $keyword): array
    {
        $keyword = is_string($keyword) ? mb_strtolower(trim($keyword)) : '';
        if ($keyword === '' || mb_strlen($keyword) > 60) {
            return $this->error('kata_kunci wajib diisi, maksimal 60 karakter.');
        }

        $like = $this->likePattern($keyword);

        $items = Patungan::visibleTo($user)
            ->where('status', '!=', PatunganStatus::Cancelled->value)
            ->where(fn ($q) => $q
                ->whereRaw("LOWER(name) LIKE ? ESCAPE '!'", [$like])
                ->orWhereRaw("LOWER(seller) LIKE ? ESCAPE '!'", [$like]))
            ->orderByRaw("CASE WHEN status = 'open' THEN 0 ELSE 1 END")
            ->orderBy('closes_at')
            ->limit(self::LIMIT_SEARCH)
            ->get();

        return $this->ok($items, $items->isEmpty() ? 'Tidak ada barang yang cocok di RT ini.' : null);
    }

    private function open(User $user): array
    {
        $items = Patungan::visibleTo($user)
            ->where('status', PatunganStatus::Open->value)
            ->where('closes_at', '>', now())
            ->orderBy('closes_at')
            ->limit(self::LIMIT_OPEN)
            ->get();

        return $this->ok($items, $items->isEmpty() ? 'Belum ada patungan yang terbuka di RT ini.' : null);
    }

    private function compare(User $user, mixed $id): array
    {
        $patungan = is_string($id) && $id !== '' && strlen($id) <= 64
            ? Patungan::visibleTo($user)->whereKey($id)->first()
            : null;

        if ($patungan === null) {
            return $this->error('Patungan tidak ditemukan di RT ini.');
        }

        $saving = max(0, $patungan->normal_price - $patungan->group_price);

        return [
            'payload' => [
                'id' => $patungan->id,
                'nama' => $patungan->name,
                'satuan' => $patungan->unit,
                'harga_normal' => $patungan->normal_price,
                'harga_patungan' => $patungan->group_price,
                'hemat_per_satuan' => $saving,
                'hemat_persen' => $patungan->normal_price > 0 ? (int) round($saving / $patungan->normal_price * 100) : 0,
                'catatan' => 'Harga normal adalah harga acuan di data NAURA, bukan harga pasar atau toko lain.',
            ],
            'is_error' => false,
            'seen' => [$patungan->id => $patungan->name],
        ];
    }

    /** Tanda seru sebagai escape supaya % dan _ dari pengguna bukan wildcard; jalan di sqlite maupun PostgreSQL. */
    private function likePattern(string $keyword): string
    {
        return '%'.addcslashes($keyword, '!%_').'%';
    }

    /** @param iterable<Patungan> $items */
    private function ok(iterable $items, ?string $note): array
    {
        $rows = [];
        $seen = [];
        foreach ($items as $p) {
            $rows[] = [
                'id' => $p->id,
                'nama' => $p->name,
                'penjual' => $p->seller,
                'satuan' => $p->unit,
                'harga_normal' => $p->normal_price,
                'harga_patungan' => $p->group_price,
                'kuota_terkumpul' => $p->collected_qty,
                'kuota_target' => $p->target_qty,
                'sisa_kuota' => $p->remaining(),
                'status' => $p->status->value,
                'bisa_diikuti' => $p->isJoinable() && $p->remaining() > 0,
                'tutup_pada' => $p->closes_at->toIso8601String(),
                'sisa_menit' => max(0, (int) now()->diffInMinutes($p->closes_at, false)),
                'ambil_di' => $p->pickup_place,
                'waktu_ambil' => $p->pickup_time,
            ];
            $seen[$p->id] = $p->name;
        }

        return [
            'payload' => ['jumlah' => count($rows), 'hasil' => $rows] + ($note === null ? [] : ['catatan' => $note]),
            'is_error' => false,
            'seen' => $seen,
        ];
    }

    private function error(string $message): array
    {
        return ['payload' => ['galat' => $message], 'is_error' => true, 'seen' => []];
    }
}
