<?php

namespace App\Services\Routing;

final readonly class RouteResult
{
    /**
     * @param  string  $polyline  encoded polyline presisi 5
     * @param  list<array{distance_m: int, duration_s: int}>  $legs  satu per ruas antar dua titik berurutan
     */
    public function __construct(
        public string $polyline,
        public int $distanceM,
        public int $durationS,
        public array $legs,
    ) {}
}
