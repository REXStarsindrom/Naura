<?php

namespace App\Http\Controllers;

use App\Enums\DeliveryStatus;
use App\Exceptions\DeliveryError;
use App\Models\Delivery;
use App\Models\DriverProfile;
use App\Models\LocationPing;
use App\Support\Geo;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

class DriverController extends Controller
{
    public function profile(Request $request): JsonResponse
    {
        return response()->json($this->payload($request->user()->driverProfile));
    }

    public function online(Request $request): JsonResponse
    {
        $profile = $request->user()->driverProfile;
        $profile->forceFill(['is_online' => true])->save();

        return response()->json($this->payload($profile));
    }

    /** Offline ditolak selama masih ada job aktif (diterima atau sedang mengantar). */
    public function offline(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($this->activeDelivery($user->id) !== null) {
            throw new DeliveryError('has_active_job', 409);
        }

        $profile = $user->driverProfile;
        $profile->forceFill(['is_online' => false])->save();

        return response()->json($this->payload($profile));
    }

    /**
     * Ping lokasi. Hanya saat online. `recorded_at` opsional (ping dari antrean lokal yang terlambat
     * terkirim): posisi terakhir hanya maju, tidak pernah mundur ke ping yang lebih tua.
     */
    public function location(Request $request): JsonResponse
    {
        $user = $request->user();
        $profile = $user->driverProfile;
        if (! $profile->is_online) {
            throw new DeliveryError('not_online', 409);
        }

        $data = $request->validate([
            'lat' => ['required', 'numeric', 'between:'.Geo::LAT_MIN.','.Geo::LAT_MAX],
            'lng' => ['required', 'numeric', 'between:'.Geo::LNG_MIN.','.Geo::LNG_MAX],
            'speed' => ['nullable', 'numeric', 'between:0,100'], // m/s
            'heading' => ['nullable', 'numeric', 'between:0,360'],
            'recorded_at' => ['bail', 'nullable', 'date', function (string $attribute, mixed $value, \Closure $fail) {
                $at = Carbon::parse($value);
                if ($at->isAfter(now()->addMinute()) || $at->isBefore(now()->subDay())) {
                    $fail('Waktu ping harus dalam 24 jam terakhir dan tidak di masa depan.');
                }
            }],
        ]);

        $at = isset($data['recorded_at']) ? Carbon::parse($data['recorded_at']) : now();

        LocationPing::create([
            'driver_id' => $user->id,
            'delivery_id' => $this->activeDelivery($user->id)?->id,
            'lat' => $data['lat'],
            'lng' => $data['lng'],
            'speed' => $data['speed'] ?? null,
            'heading' => $data['heading'] ?? null,
            'recorded_at' => $at,
        ]);

        DriverProfile::whereKey($profile->id)
            ->where(fn ($q) => $q->whereNull('last_seen_at')->orWhere('last_seen_at', '<=', $at))
            ->update(['last_lat' => $data['lat'], 'last_lng' => $data['lng'], 'last_seen_at' => $at]);

        return response()->json(['ok' => true]);
    }

    private function activeDelivery(int $driverId): ?Delivery
    {
        return Delivery::where('driver_id', $driverId)
            ->whereIn('status', [DeliveryStatus::Accepted->value, DeliveryStatus::PickedUp->value])
            ->first();
    }

    private function payload(DriverProfile $profile): array
    {
        return [
            'vehicle' => $profile->vehicle,
            'plate' => $profile->plate,
            'is_online' => $profile->is_online,
            'last_lat' => $profile->last_lat,
            'last_lng' => $profile->last_lng,
            'last_seen_at' => $profile->last_seen_at,
            'verified_at' => $profile->verified_at,
        ];
    }
}
