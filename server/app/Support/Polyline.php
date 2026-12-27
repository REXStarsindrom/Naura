<?php

namespace App\Support;

/** Encoded polyline presisi 5 (format Google, sama dengan `geometries=polyline` OSRM). */
class Polyline
{
    /** @param list<array{0: float, 1: float}> $points [lat, lng] */
    public static function encode(array $points): string
    {
        $out = '';
        $prevLat = $prevLng = 0;
        foreach ($points as [$lat, $lng]) {
            $la = (int) round($lat * 1e5);
            $ln = (int) round($lng * 1e5);
            $out .= self::chunk($la - $prevLat).self::chunk($ln - $prevLng);
            $prevLat = $la;
            $prevLng = $ln;
        }

        return $out;
    }

    private static function chunk(int $value): string
    {
        $value = $value < 0 ? ~($value << 1) : $value << 1;
        $out = '';
        while ($value >= 0x20) {
            $out .= chr((0x20 | ($value & 0x1F)) + 63);
            $value >>= 5;
        }

        return $out.chr($value + 63);
    }
}
