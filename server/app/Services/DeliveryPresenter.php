<?php

namespace App\Services;

use App\Enums\Fulfillment;
use App\Models\Delivery;
use App\Models\DeliveryStop;
use App\Models\User;
use App\Support\Geo;

/**
 * Bentuk JSON delivery per pembaca. Kode serah terima HANYA keluar dari wargaStop() ke pemiliknya;
 * semua bentuk untuk driver dan admin tidak punya kuncinya sama sekali.
 */
class DeliveryPresenter
{
    private const STOP_SAMPLE = 3; // desimal koordinat untuk driver yang belum menerima job (sekitar 110 m)

    public static function patungan(Delivery $delivery): array
    {
        $p = $delivery->patungan;

        return [
            'id' => $p->id, 'name' => $p->name, 'seller' => $p->seller, 'unit' => $p->unit,
            'qty' => $p->collected_qty, 'pickup_place' => $p->pickup_place, 'pickup_time' => $p->pickup_time,
        ];
    }

    /** Kartu job di papan driver atau daftar milik driver. Perlu relasi patungan dan stops. */
    public static function jobSummary(Delivery $delivery, ?array $driverPosition = null): array
    {
        $first = $delivery->stops->first();

        return [
            'id' => $delivery->id,
            'status' => $delivery->status->value,
            'fulfillment' => $delivery->fulfillment->value,
            'fee' => $delivery->fee,
            'stops_count' => $delivery->stops->count(),
            'distance_m' => $driverPosition !== null && $first !== null
                ? (int) round(Geo::distanceM($driverPosition[0], $driverPosition[1], $first->lat, $first->lng))
                : null,
            'created_at' => $delivery->created_at,
            'patungan' => self::patungan($delivery),
        ];
    }

    /** $assigned = job ini milik pembaca. Yang belum: tanpa nama dan alamat, koordinat dikaburkan. */
    public static function jobDetail(Delivery $delivery, bool $assigned, ?array $driverPosition = null): array
    {
        return self::jobSummary($delivery, $driverPosition) + [
            'assigned_at' => $delivery->assigned_at,
            'picked_up_at' => $delivery->picked_up_at,
            'completed_at' => $delivery->completed_at,
            'stops' => $delivery->stops->map(fn (DeliveryStop $s) => self::driverStop($s, $assigned))->all(),
        ];
    }

    public static function driverStop(DeliveryStop $stop, bool $assigned = true): array
    {
        if (! $assigned) {
            return [
                'id' => $stop->id, 'seq' => $stop->seq, 'status' => $stop->status->value,
                'lat' => round($stop->lat, self::STOP_SAMPLE), 'lng' => round($stop->lng, self::STOP_SAMPLE),
                'cod_amount' => $stop->cod_amount,
            ];
        }

        return [
            'id' => $stop->id,
            'seq' => $stop->seq,
            'status' => $stop->status->value,
            'recipient_name' => $stop->user?->name,
            'address' => $stop->address,
            'lat' => $stop->lat,
            'lng' => $stop->lng,
            'cod_amount' => $stop->cod_amount,
            'cod_collected' => $stop->cod_collected_at !== null,
            'arrived_at' => $stop->arrived_at,
            'delivered_at' => $stop->delivered_at,
            'handover_method' => $stop->handover_method,
            'code_locked' => $stop->code_attempts >= (int) config('delivery.handover_max_attempts'),
        ];
    }

    /** Titik milik warga ini: titiknya sendiri (mode rumah), atau satu-satunya titik posko. */
    public static function myStop(Delivery $delivery, User $user): ?DeliveryStop
    {
        $stops = $delivery->stops;

        return $stops->first(fn (DeliveryStop $s) => $s->user_id === $user->id)
            ?? ($delivery->fulfillment === Fulfillment::Posko ? $stops->first() : null);
    }

    public static function wargaStop(DeliveryStop $stop, User $user): array
    {
        // Titik tanpa pemilik (posko tanpa pembuka patungan): semua peserta memegang kodenya.
        $mine = $stop->user_id === null || $stop->user_id === $user->id;

        return [
            'id' => $stop->id,
            'seq' => $stop->seq,
            'status' => $stop->status->value,
            'address' => $stop->address,
            'lat' => $stop->lat,
            'lng' => $stop->lng,
            'handover_code' => $mine ? $stop->handover_code : null,
            'cod_amount' => $stop->cod_amount,
            'cod_collected' => $stop->cod_collected_at !== null,
            'arrived_at' => $stop->arrived_at,
            'delivered_at' => $stop->delivered_at,
        ];
    }

    /** Perlu relasi patungan, driver.driverProfile, stops. */
    public static function forWarga(Delivery $delivery, User $user): array
    {
        $mine = self::myStop($delivery, $user);
        $profile = $delivery->driver?->driverProfile;

        return [
            'id' => $delivery->id,
            'status' => $delivery->status->value,
            'fulfillment' => $delivery->fulfillment->value,
            'patungan' => self::patungan($delivery),
            'driver' => $delivery->driver === null ? null : [
                'name' => $delivery->driver->name,
                'phone' => $delivery->driver->phone,
                'vehicle' => $profile?->vehicle,
                'plate' => $profile?->plate,
            ],
            'stops_total' => $delivery->stops->count(),
            'stops_delivered' => $delivery->stops->filter(fn (DeliveryStop $s) => $s->status->value === 'delivered')->count(),
            'my_stop' => $mine === null ? null : self::wargaStop($mine, $user),
            'created_at' => $delivery->created_at,
            'assigned_at' => $delivery->assigned_at,
            'picked_up_at' => $delivery->picked_up_at,
            'completed_at' => $delivery->completed_at,
        ];
    }
}
