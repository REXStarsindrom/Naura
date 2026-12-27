<?php

namespace App\Console\Commands;

use App\Models\LocationPing;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('location-pings:prune {--days= : lebih tua dari ini dihapus (bawaan: config delivery.ping_retention_days)}')]
#[Description('Hapus riwayat titik lokasi driver yang lebih tua dari 30 hari (privasi)')]
class PruneLocationPings extends Command
{
    public function handle(): int
    {
        $days = (int) ($this->option('days') ?? config('delivery.ping_retention_days'));
        $deleted = LocationPing::where('recorded_at', '<', now()->subDays($days))->delete();

        $this->info("Titik lokasi dihapus: {$deleted}");

        return self::SUCCESS;
    }
}
