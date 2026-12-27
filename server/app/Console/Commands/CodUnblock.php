<?php

namespace App\Console\Commands;

use App\Models\User;
use App\Support\Phone;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('cod:unblock {phone : Nomor HP warga}')]
#[Description('Buka kembali bayar tunai (COD) untuk warga')]
class CodUnblock extends Command
{
    public function handle(): int
    {
        $phone = Phone::normalize((string) $this->argument('phone'));
        $user = $phone === null ? null : User::where('phone', $phone)->first();
        if ($user === null) {
            $this->error('Warga dengan nomor itu tidak ditemukan.');

            return self::FAILURE;
        }

        $user->cod_blocked_at = null;
        $user->save();
        $this->info("COD dibuka untuk {$user->phone}.");

        return self::SUCCESS;
    }
}
