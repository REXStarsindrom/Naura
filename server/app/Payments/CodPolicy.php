<?php

namespace App\Payments;

use App\Models\Participation;
use App\Models\Patungan;
use App\Models\User;

/**
 * Aturan bayar tunai. Satu-satunya tempat angka dan syaratnya hidup: JoinPatungan
 * (menegakkan) dan payment-options (memberitahu app) memakai kelas yang sama.
 * Angkanya asumsi di config/naura.php sampai Captain memutuskan (U.7).
 */
class CodPolicy
{
    /** @return array{max_open: int, max_total: int, open_count: int, open_total: int} */
    public function usage(User $user): array
    {
        $open = Participation::where('user_id', $user->id)->where('status', Participation::PENDING_COD);

        return [
            'max_open' => (int) config('naura.cod.max_open'),
            'max_total' => (int) config('naura.cod.max_total'),
            'open_count' => (clone $open)->count(),
            'open_total' => (int) (clone $open)->sum('amount'),
        ];
    }

    /**
     * Pelanggaran pertama kalau $user ikut $patungan dengan COD senilai $amount, atau null kalau boleh.
     * Panggil di dalam transaksi setelah mengunci baris user supaya hitungan tidak balapan.
     *
     * @return (array{error: string}&array<string, mixed>)|null
     */
    public function violation(User $user, Patungan $patungan, int $amount): ?array
    {
        if (! config('naura.cod.enabled') || ! $this->pickupAtPosko($patungan)) {
            return ['error' => 'cod_unavailable'];
        }

        if ($user->cod_blocked_at !== null) {
            return ['error' => 'cod_blocked'];
        }

        $u = $this->usage($user);

        if ($u['max_open'] < $u['open_count'] + 1) {
            return ['error' => 'cod_limit_count', ...$u];
        }

        if ($u['max_total'] < $u['open_total'] + $amount) {
            return ['error' => 'cod_limit_amount', 'needed' => $amount, ...$u];
        }

        return null;
    }

    /**
     * ASUMSI: patungan belum punya kolom `fulfillment` (di Fase 3 ia hidup di `deliveries`, dibuat setelah
     * persetujuan), jadi semuanya dianggap ambil di posko dan COD boleh. Kalau `patungans.fulfillment`
     * (posko|rumah) ditambahkan, nilai selain posko ditolak di sini. Sumbernya cukup diganti di satu tempat ini.
     */
    public function pickupAtPosko(Patungan $patungan): bool
    {
        return ($patungan->getAttribute('fulfillment') ?? 'posko') === 'posko';
    }
}
