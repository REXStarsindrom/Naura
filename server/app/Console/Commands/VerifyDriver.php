<?php

namespace App\Console\Commands;

use App\Models\DriverProfile;
use App\Models\User;
use App\Support\Phone;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('driver:verify {phone : nomor HP pendaftar, mis. 0812xxxx}')]
#[Description('Verifikasi pendaftar mitra antar: profil terverifikasi dan akunnya jadi mitra_antar (sementara sebelum panel Filament)')]
class VerifyDriver extends Command
{
    public function handle(): int
    {
        $phone = Phone::normalize((string) $this->argument('phone'));
        $user = $phone === null ? null : User::where('phone', $phone)->first();
        $profile = $user === null ? null : DriverProfile::where('user_id', $user->id)->first();

        if ($profile === null) {
            $this->error('Tidak ada pendaftaran mitra antar untuk nomor itu.');

            return self::FAILURE;
        }

        try {
            $profile->verify();
        } catch (\DomainException $e) {
            $this->error($e->getMessage());

            return self::FAILURE;
        }

        $this->info("{$user->phone} terverifikasi sebagai mitra antar ({$profile->vehicle}, {$profile->plate}).");

        return self::SUCCESS;
    }
}
