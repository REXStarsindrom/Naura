<?php

namespace App\Services\Routing;

use App\Support\Geo;
use App\Support\Polyline;

/** Untuk test dan pengembangan tanpa OSRM: garis lurus antar titik, kecepatan tetap 30 km/jam. */
class FakeRoutingService implements RoutingService
{
    private const SPEED_MPS = 30000 / 3600;

    public int $routeCalls = 0;

    public int $tripCalls = 0;

    public function route(array $points): RouteResult
    {
        $this->routeCalls++;

        $legs = [];
        for ($i = 1; $i < count($points); $i++) {
            $meters = Geo::distanceM($points[$i - 1][0], $points[$i - 1][1], $points[$i][0], $points[$i][1]);
            $legs[] = ['distance_m' => (int) round($meters), 'duration_s' => (int) round($meters / self::SPEED_MPS)];
        }

        return new RouteResult(
            polyline: Polyline::encode($points),
            distanceM: array_sum(array_column($legs, 'distance_m')),
            durationS: array_sum(array_column($legs, 'duration_s')),
            legs: $legs,
        );
    }

    /** Tetangga terdekat dari titik 0. */
    public function trip(array $points): array
    {
        $this->tripCalls++;

        $order = [0];
        $left = array_keys($points);
        array_shift($left);
        while ($left !== []) {
            $from = $points[end($order)];
            usort($left, fn (int $a, int $b) => Geo::distanceM($from[0], $from[1], ...$points[$a])
                <=> Geo::distanceM($from[0], $from[1], ...$points[$b]));
            $order[] = array_shift($left);
        }

        return $order;
    }
}
