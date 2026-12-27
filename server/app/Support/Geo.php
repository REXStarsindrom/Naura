<?php

namespace App\Support;

class Geo
{
    /** Batas Indonesia yang dipakai semua validasi koordinat. */
    public const LAT_MIN = -11;

    public const LAT_MAX = 6;

    public const LNG_MIN = 95;

    public const LNG_MAX = 141;

    /** Jarak garis lurus (Haversine) dalam meter. */
    public static function distanceM(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $r = 6371000.0;
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;

        return 2 * $r * asin(min(1.0, sqrt($a)));
    }
}
