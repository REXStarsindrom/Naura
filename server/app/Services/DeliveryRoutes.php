<?php

namespace App\Services;

use App\Enums\StopStatus;
use App\Models\Delivery;
use App\Models\Rt;
use App\Services\Routing\RoutingService;
use Illuminate\Support\Facades\Cache;

/**
 * Rencana rute sisa titik sebuah delivery: titik awal -> titik yang belum diserahkan, dalam urutan
 * terbaik (OSRM `trip` bila lebih dari satu titik), lalu rute sebenarnya lewat `route`.
 * Titik awal = posisi terakhir driver bila ada, kalau tidak posko RT (penjual belum punya koordinat).
 * Hasil di-cache menurut koordinat (awal dibulatkan 4 desimal, sekitar 11 m), jadi polling warga
 * dan driver tidak membanjiri OSRM.
 */
class DeliveryRoutes
{
    public function __construct(private readonly RoutingService $routing) {}

    /**
     * Kunci hasil: origin {lat,lng,source}, polyline, distance_m, duration_s, eta_at, dan stops
     * (id, lat, lng, status, eta_s, eta_at) dalam URUTAN KUNJUNGAN. null = tidak ada titik tersisa.
     *
     * @return array<string, mixed>|null
     *
     * @throws \App\Exceptions\RoutingUnavailable
     */
    public function plan(Delivery $delivery): ?array
    {
        $remaining = $delivery->stops()->where('status', '!=', StopStatus::Delivered->value)->get();
        if ($remaining->isEmpty()) {
            return null;
        }

        [$lat, $lng, $source] = $this->origin($delivery);
        $points = [[$lat, $lng], ...$remaining->map(fn ($s) => [$s->lat, $s->lng])->all()];

        $plan = Cache::remember(
            'delivery-route:'.sha1(json_encode($points)),
            (int) config('delivery.route_cache_seconds'),
            function () use ($points) {
                $order = count($points) > 2 ? $this->routing->trip($points) : [0, 1];
                $route = $this->routing->route(array_map(fn (int $i) => $points[$i], $order));

                return [
                    'order' => $order,
                    'polyline' => $route->polyline,
                    'distance_m' => $route->distanceM,
                    'duration_s' => $route->durationS,
                    'legs' => array_column($route->legs, 'duration_s'),
                ];
            },
        );

        $stops = [];
        $elapsed = 0;
        foreach (array_slice($plan['order'], 1) as $n => $pointIndex) {
            $elapsed += $plan['legs'][$n] ?? 0;
            $stop = $remaining[$pointIndex - 1];
            $stops[] = [
                'id' => $stop->id,
                'lat' => $stop->lat,
                'lng' => $stop->lng,
                'status' => $stop->status->value,
                'eta_s' => $elapsed,
                'eta_at' => now()->addSeconds($elapsed),
            ];
        }

        return [
            'origin' => ['lat' => $lat, 'lng' => $lng, 'source' => $source],
            'polyline' => $plan['polyline'],
            'distance_m' => $plan['distance_m'],
            'duration_s' => $plan['duration_s'],
            'eta_at' => now()->addSeconds($plan['duration_s']),
            'stops' => $stops,
        ];
    }

    /** @return array{0: float, 1: float, 2: string} */
    private function origin(Delivery $delivery): array
    {
        $profile = $delivery->driver?->driverProfile;
        if ($profile?->last_lat !== null && $profile?->last_lng !== null) {
            return [round($profile->last_lat, 4), round($profile->last_lng, 4), 'driver'];
        }

        $rt = Rt::findOrFail($delivery->patungan->rt_id);

        return [$rt->posko_lat, $rt->posko_lng, 'posko'];
    }
}
