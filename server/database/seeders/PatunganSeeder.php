<?php

namespace Database\Seeders;

use App\Models\Patungan;
use App\Models\Rt;
use Illuminate\Database\Seeder;

class PatunganSeeder extends Seeder
{
    /**
     * Data awal yang sama dengan prototype React Native, di RT 05.
     * Ulang dari nol: php artisan migrate:fresh --seed
     */
    public function run(): void
    {
        $rtId = Rt::where('name', 'RT 05 / RW 03')->value('id');

        $rows = [
            ['beras-1', 'Beras', 'Penggilingan Sri Rejeki', 'kg', 15500, 13000, 15, 25, 2, 'Rumah Bu Sari'],
            ['telur-1', 'Telur', 'Peternakan Jaya Makmur', 'kg', 31000, 27500, 4, 15, 2, 'Rumah Bu Sari'],
            ['minyak-1', 'Minyak Goreng', 'Toko Grosir Berkah', 'L', 18500, 16000, 12, 20, 3, 'Posko RT 05'],
            ['gula-1', 'Gula Pasir', 'Toko Grosir Berkah', 'kg', 17500, 15500, 8, 15, 3, 'Posko RT 05'],
        ];

        foreach ($rows as [$id, $name, $seller, $unit, $normal, $group, $collected, $target, $days, $place]) {
            Patungan::create([
                'id' => $id,
                'rt_id' => $rtId,
                'name' => $name,
                'seller' => $seller,
                'unit' => $unit,
                'normal_price' => $normal,
                'group_price' => $group,
                'collected_qty' => $collected,
                'target_qty' => $target,
                'status' => 'open',
                'closes_at' => now()->addDays($days)->setTime(20, 0),
                'pickup_place' => $place,
                'pickup_time' => 'Sabtu, 09.00–12.00',
            ]);
        }
    }
}
