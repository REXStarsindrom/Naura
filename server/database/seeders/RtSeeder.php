<?php

namespace Database\Seeders;

use App\Models\Rt;
use Illuminate\Database\Seeder;

class RtSeeder extends Seeder
{
    /** Koordinat posko adalah placeholder di sekitar Tegallega; ganti dengan titik asli. */
    public function run(): void
    {
        $rts = [
            ['RT 04 / RW 03', 'Posko RT 04', -6.9346, 107.6032],
            ['RT 05 / RW 03', 'Posko RT 05', -6.9339, 107.6047],
            ['RT 06 / RW 03', 'Posko RT 06', -6.9328, 107.6061],
        ];

        foreach ($rts as [$name, $posko, $lat, $lng]) {
            Rt::updateOrCreate(['name' => $name], [
                'kelurahan' => 'Tegallega',
                'posko_name' => $posko,
                'posko_lat' => $lat,
                'posko_lng' => $lng,
            ]);
        }
    }
}
