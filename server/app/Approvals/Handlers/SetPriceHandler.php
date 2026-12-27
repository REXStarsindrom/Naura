<?php

namespace App\Approvals\Handlers;

use App\Approvals\ActionFailed;
use App\Approvals\ActionHandler;
use App\Enums\PatunganStatus;
use App\Models\Patungan;

class SetPriceHandler implements ActionHandler
{
    public function rules(): array
    {
        return [
            'patungan_id' => ['required', 'string', 'exists:patungans,id'],
            'new_price' => ['required', 'integer', 'min:1'],
        ];
    }

    public function describe(array $payload): array
    {
        $patungan = Patungan::find($payload['patungan_id'] ?? null);
        if ($patungan === null) {
            return ['title' => 'Ubah harga patungan', 'summary' => 'Patungan yang dimaksud sudah tidak ada.'];
        }

        $old = self::rupiah($patungan->group_price);
        $new = self::rupiah((int) ($payload['new_price'] ?? 0));

        return [
            'title' => "Ubah harga patungan {$patungan->name}",
            'summary' => "Harga patungan {$patungan->name} diubah dari {$old} menjadi {$new} per {$patungan->unit}. "
                .'Warga yang sudah ikut dan membayar tetap memakai harga lama.',
        ];
    }

    /** Hanya mengubah harga patungan; participations.amount peserta lama tidak disentuh. */
    public function execute(array $payload): array
    {
        $patungan = Patungan::whereKey($payload['patungan_id'] ?? null)->lockForUpdate()->first()
            ?? throw new ActionFailed('Patungan tidak ditemukan.');

        if ($patungan->status !== PatunganStatus::Open) {
            throw new ActionFailed("Harga hanya bisa diubah selama patungan terbuka (status sekarang: {$patungan->status->value}).");
        }

        $new = (int) ($payload['new_price'] ?? 0);
        if ($new < 1 || $new >= $patungan->normal_price) {
            throw new ActionFailed('Harga baru harus di atas Rp0 dan di bawah harga normal '.self::rupiah($patungan->normal_price).'.');
        }

        $old = $patungan->group_price;
        $patungan->update(['group_price' => $new]);

        return ['patungan_id' => $patungan->id, 'old_price' => $old, 'new_price' => $new];
    }

    private static function rupiah(int $amount): string
    {
        return 'Rp'.number_format($amount, 0, ',', '.');
    }
}
