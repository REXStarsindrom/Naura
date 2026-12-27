<?php

namespace App\Console\Commands;

use App\Models\Remittance;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('remittance:confirm {id : id setoran}')]
#[Description('Konfirmasi setoran tunai driver sudah diterima: tunai terutang driver berkurang sebesar setoran (sementara sebelum panel Filament)')]
class ConfirmRemittance extends Command
{
    public function handle(): int
    {
        $remittance = Remittance::find((int) $this->argument('id'));
        if ($remittance === null) {
            $this->error('Setoran tidak ditemukan.');

            return self::FAILURE;
        }

        if (! $remittance->confirm()) {
            $this->info("Setoran #{$remittance->id} sudah dikonfirmasi sebelumnya, tidak ada perubahan.");

            return self::SUCCESS;
        }

        $this->info("Setoran #{$remittance->id} (Rp {$remittance->amount}) dikonfirmasi.");

        return self::SUCCESS;
    }
}
