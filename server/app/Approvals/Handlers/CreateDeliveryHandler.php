<?php

namespace App\Approvals\Handlers;

use App\Actions\CreateDelivery;
use App\Approvals\ActionFailed;
use App\Approvals\ActionHandler;
use App\Enums\PatunganStatus;
use App\Models\Patungan;
use Illuminate\Database\Eloquent\Model;

class CreateDeliveryHandler implements ActionHandler
{
    /** Kelas aksi dibuat belakangan (tugas 3.3); sampai ada, aksi ini gagal dengan pesan jelas. */
    public function __construct(private readonly string $action = CreateDelivery::class) {}

    public function rules(): array
    {
        return ['patungan_id' => ['required', 'string', 'exists:patungans,id']];
    }

    public function describe(array $payload): array
    {
        $patungan = Patungan::find($payload['patungan_id'] ?? null);
        if ($patungan === null) {
            return ['title' => 'Buat pengantaran', 'summary' => 'Patungan yang dimaksud sudah tidak ada.'];
        }

        return [
            'title' => "Buat pengantaran {$patungan->name}",
            'summary' => "Buat pengantaran untuk pesanan patungan {$patungan->name} yang sudah terpenuhi ({$patungan->collected_qty} {$patungan->unit}).",
        ];
    }

    public function execute(array $payload): array
    {
        if (! class_exists($this->action) && ! app()->bound($this->action)) {
            throw new ActionFailed('Fitur pengantaran belum tersedia di server ini, usulan tidak dijalankan.');
        }

        $patungan = Patungan::whereKey($payload['patungan_id'] ?? null)->lockForUpdate()->first()
            ?? throw new ActionFailed('Patungan tidak ditemukan.');

        if ($patungan->status !== PatunganStatus::Fulfilled) {
            throw new ActionFailed("Pengantaran hanya bisa dibuat untuk patungan yang sudah terpenuhi (status sekarang: {$patungan->status->value}).");
        }

        $delivery = app($this->action)($patungan);

        return $delivery instanceof Model ? ['delivery_id' => $delivery->getKey()] : [];
    }
}
