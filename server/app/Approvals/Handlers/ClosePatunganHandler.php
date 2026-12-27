<?php

namespace App\Approvals\Handlers;

use App\Approvals\ActionFailed;
use App\Approvals\ActionHandler;
use App\Enums\PatunganStatus;
use App\Models\Patungan;
use Illuminate\Support\Facades\Artisan;

class ClosePatunganHandler implements ActionHandler
{
    public function rules(): array
    {
        return ['patungan_id' => ['required', 'string', 'exists:patungans,id']];
    }

    public function describe(array $payload): array
    {
        $patungan = Patungan::find($payload['patungan_id'] ?? null);
        if ($patungan === null) {
            return ['title' => 'Tutup patungan', 'summary' => 'Patungan yang dimaksud sudah tidak ada.'];
        }

        $progress = "Terkumpul {$patungan->collected_qty} dari {$patungan->target_qty} {$patungan->unit}.";
        $outcome = $patungan->remaining() === 0
            ? 'Kuota sudah penuh, jadi pesanan diteruskan.'
            : 'Kuota belum penuh, jadi patungan dibatalkan dan dana peserta kembali ke dompet masing-masing.';

        return [
            'title' => "Tutup patungan {$patungan->name}",
            'summary' => "Patungan {$patungan->name} ditutup sekarang, sebelum batas waktunya. {$progress} {$outcome}",
        ];
    }

    /**
     * Tutup lewat jalur yang sama dengan penutup terjadwal (status, refund, idempotensi),
     * jadi tidak ada logika uang kedua: majukan deadline lalu panggil perintahnya.
     */
    public function execute(array $payload): array
    {
        $patungan = Patungan::whereKey($payload['patungan_id'] ?? null)->lockForUpdate()->first()
            ?? throw new ActionFailed('Patungan tidak ditemukan.');

        if ($patungan->status !== PatunganStatus::Open) {
            throw new ActionFailed("Patungan {$patungan->name} sudah tidak terbuka (status: {$patungan->status->value}).");
        }

        $patungan->update(['closes_at' => now()->subMinute()]);
        Artisan::call('patungan:close-expired');

        $status = $patungan->fresh()->status;
        if ($status === PatunganStatus::Open) {
            throw new ActionFailed("Patungan {$patungan->name} gagal ditutup.");
        }

        return ['patungan_id' => $patungan->id, 'status' => $status->value];
    }
}
