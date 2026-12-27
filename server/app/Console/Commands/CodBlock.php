<?php

namespace App\Console\Commands;

use App\Models\User;
use App\Support\Phone;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('cod:block {phone : Nomor HP warga}')]
#[Description('Larang warga memakai bayar tunai (COD). Sanksi diisi manual sampai alur serah terima driver ada')]
class CodBlock extends Command
{
    public function handle(): int
    {
        $user = $this->findUser();
        if ($user === null) {
            return self::FAILURE;
        }

        // Cap waktu pertama dipertahankan kalau sudah diblokir.
        $user->cod_blocked_at ??= now();
        $user->save();
        $this->info("COD diblokir untuk {$user->phone}.");

        return self::SUCCESS;
    }

    private function findUser(): ?User
    {
        $phone = Phone::normalize((string) $this->argument('phone'));
        $user = $phone === null ? null : User::where('phone', $phone)->first();
        if ($user === null) {
            $this->error('Warga dengan nomor itu tidak ditemukan.');
        }

        return $user;
    }
}
