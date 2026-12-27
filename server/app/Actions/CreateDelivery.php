<?php

namespace App\Actions;

use App\Enums\DeliveryStatus;
use App\Enums\Fulfillment;
use App\Enums\PatunganStatus;
use App\Enums\PaymentMethod;
use App\Exceptions\DeliveryError;
use App\Models\Delivery;
use App\Models\DeliveryStop;
use App\Models\Participation;
use App\Models\Patungan;
use App\Models\Rt;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class CreateDelivery
{
    /**
     * Satu delivery per patungan, hanya untuk patungan `fulfilled`. Idempoten: memanggil lagi
     * mengembalikan delivery yang sama tanpa titik baru. Dipanggil aksi persetujuan `create_delivery`.
     *
     * Mode posko = satu titik (koordinat posko RT). Mode rumah = satu titik per warga peserta yang
     * punya alamat; kalau tidak ada satu pun yang beralamat, jatuh ke mode posko supaya job tidak
     * pernah tanpa titik.
     *
     * @throws DeliveryError patungan_not_fulfilled (409)
     */
    public function __invoke(Patungan $patungan, ?Fulfillment $fulfillment = null): Delivery
    {
        try {
            return DB::transaction(fn () => $this->run($patungan->getKey(), $fulfillment ?? Fulfillment::Posko));
        } catch (UniqueConstraintViolationException) {
            // Dua pemanggil berbarengan; yang kalah memakai hasil yang menang.
            return Delivery::where('patungan_id', $patungan->getKey())->firstOrFail();
        }
    }

    private function run(string $patunganId, Fulfillment $wanted): Delivery
    {
        $patungan = Patungan::whereKey($patunganId)->lockForUpdate()->firstOrFail();

        $existing = Delivery::where('patungan_id', $patunganId)->first();
        if ($existing !== null) {
            return $existing;
        }

        if ($patungan->status !== PatunganStatus::Fulfilled) {
            throw new DeliveryError('patungan_not_fulfilled', 409, ['status' => $patungan->status->value]);
        }

        $participations = Participation::with('user')
            ->where('patungan_id', $patunganId)
            ->whereNotIn('status', [Participation::REFUNDED, Participation::CANCELLED])
            ->orderBy('id')
            ->get();

        $stops = $wanted === Fulfillment::Rumah ? $this->houseStops($participations) : [];
        $fulfillment = $stops === [] ? Fulfillment::Posko : Fulfillment::Rumah;
        if ($stops === []) {
            $stops = [$this->poskoStop($patungan, $participations)];
        }

        $delivery = Delivery::create([
            'patungan_id' => $patunganId,
            'status' => DeliveryStatus::Pending,
            'fulfillment' => $fulfillment,
            'fee' => (int) config('delivery.fee_base') + (int) config('delivery.fee_per_stop') * count($stops),
        ]);

        foreach (array_values($stops) as $i => $stop) {
            DeliveryStop::create($stop + [
                'delivery_id' => $delivery->id,
                'seq' => $i + 1,
                'handover_code' => str_pad((string) random_int(0, 9999), 4, '0', STR_PAD_LEFT),
            ]);
        }

        return $delivery;
    }

    /** Pemilik titik posko = pembuka patungan; tanpa pembuka, semua peserta berhak atas kodenya. */
    private function poskoStop(Patungan $patungan, Collection $participations): array
    {
        $rt = Rt::findOrFail($patungan->rt_id);

        return [
            'user_id' => $patungan->opener_id,
            'lat' => $rt->posko_lat,
            'lng' => $rt->posko_lng,
            'address' => $rt->posko_name,
            'cod_amount' => $this->codTotal($participations),
        ];
    }

    private function houseStops(Collection $participations): array
    {
        return $participations
            ->groupBy('user_id')
            ->filter(fn (Collection $rows) => $rows->first()->user?->address_lat !== null)
            ->map(function (Collection $rows) {
                $user = $rows->first()->user;

                return [
                    'user_id' => $user->id,
                    'lat' => $user->address_lat,
                    'lng' => $user->address_lng,
                    'address' => $user->address_text,
                    'cod_amount' => $this->codTotal($rows),
                ];
            })
            ->values()
            ->all();
    }

    private function codTotal(Collection $participations): int
    {
        return (int) $participations->filter(fn (Participation $p) => $p->payment_method === PaymentMethod::Cod)->sum('amount');
    }
}
