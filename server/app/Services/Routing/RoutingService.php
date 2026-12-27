<?php

namespace App\Services\Routing;

use App\Exceptions\RoutingUnavailable;
use Illuminate\Container\Attributes\Bind;

/** Titik = [lat, lng]. Produksi dan lokal: OSRM; di testing: versi palsu tanpa jaringan. */
#[Bind(FakeRoutingService::class, environments: ['testing'])]
#[Bind(OsrmRoutingService::class)]
interface RoutingService
{
    /**
     * Rute berurutan lewat semua titik (minimal dua).
     *
     * @param  list<array{0: float, 1: float}>  $points
     *
     * @throws RoutingUnavailable
     */
    public function route(array $points): RouteResult;

    /**
     * Urutan kunjungan terbaik. Titik 0 tetap titik awal. Hasil: indeks titik input dalam urutan
     * kunjungan, selalu dimulai 0 (mis. [0, 2, 1, 3]).
     *
     * @param  list<array{0: float, 1: float}>  $points
     * @return list<int>
     *
     * @throws RoutingUnavailable
     */
    public function trip(array $points): array;
}
