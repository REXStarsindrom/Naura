<?php

namespace App\Services\Routing;

use App\Exceptions\RoutingUnavailable;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Response;
use Illuminate\Support\Facades\Http;

/**
 * OSRM HTTP API v1 (project-osrm.org/docs/v5.24.0/api): koordinat `lng,lat` dipisah `;`.
 * Rute lewat `route/v1/driving` (overview=full, geometries=polyline = presisi 5, steps=false);
 * urutan titik lewat `trip/v1/driving` (roundtrip=true, source=first). `trip` dengan
 * roundtrip=false hanya mendukung source=first + destination=last, jadi tidak cocok untuk
 * "titik akhir bebas"; rute sebenarnya lalu dihitung ulang lewat `route` pada urutan itu.
 */
class OsrmRoutingService implements RoutingService
{
    private const PROFILE = 'driving';

    public function __construct(private readonly ?string $baseUrl = null) {}

    public function route(array $points): RouteResult
    {
        $json = $this->get('route', $points, [
            'overview' => 'full',
            'geometries' => 'polyline',
            'steps' => 'false',
            'alternatives' => 'false',
        ]);

        $route = $json['routes'][0] ?? throw new RoutingUnavailable('OSRM tidak mengembalikan rute.');

        return new RouteResult(
            polyline: (string) $route['geometry'],
            distanceM: (int) round($route['distance']),
            durationS: (int) round($route['duration']),
            legs: array_map(
                fn (array $leg) => ['distance_m' => (int) round($leg['distance']), 'duration_s' => (int) round($leg['duration'])],
                $route['legs'] ?? [],
            ),
        );
    }

    public function trip(array $points): array
    {
        $json = $this->get('trip', $points, [
            'roundtrip' => 'true',
            'source' => 'first',
            'overview' => 'false',
            'steps' => 'false',
        ]);

        $order = [];
        foreach ($json['waypoints'] ?? [] as $input => $waypoint) {
            $order[(int) $waypoint['waypoint_index']] = $input;
        }
        ksort($order);

        if (count($order) !== count($points)) {
            throw new RoutingUnavailable('Urutan trip OSRM tidak lengkap.');
        }

        return array_values($order);
    }

    /** @return array<string, mixed> */
    private function get(string $service, array $points, array $query): array
    {
        $base = rtrim((string) ($this->baseUrl ?? config('delivery.osrm_url')), '/');
        if ($base === '') {
            throw new RoutingUnavailable('OSRM_URL belum diisi.');
        }

        $coords = implode(';', array_map(
            fn (array $p) => number_format($p[1], 6, '.', '').','.number_format($p[0], 6, '.', ''),
            $points,
        ));

        try {
            /** @var Response $response */
            $response = Http::timeout((int) config('delivery.osrm_timeout_seconds'))
                ->acceptJson()
                ->get("{$base}/{$service}/v1/".self::PROFILE."/{$coords}", $query);
        } catch (ConnectionException $e) {
            throw new RoutingUnavailable('OSRM tidak terjangkau.', 0, $e);
        }

        $json = $response->json();
        if (! $response->successful() || ! is_array($json) || ($json['code'] ?? null) !== 'Ok') {
            throw new RoutingUnavailable('OSRM menolak: '.($json['code'] ?? $response->status()));
        }

        return $json;
    }
}
