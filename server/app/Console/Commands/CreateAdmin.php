<?php

namespace App\Console\Commands;

use App\Enums\UserRole;
use App\Models\AuditLog;
use App\Models\User;
use App\Support\Phone;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;

#[Signature('admin:create {phone : nomor HP, mis. 0812-3456-7890} {name : nama yang tampil di panel} {--password= : kata sandi (min. 8 karakter); kosongkan supaya ditanya}')]
#[Description('Buat admin (atau naikkan akun yang ada jadi admin) untuk panel web /admin')]
class CreateAdmin extends Command
{
    public function handle(): int
    {
        $phone = Phone::normalize((string) $this->argument('phone'));
        if ($phone === null) {
            $this->error('Nomor HP tidak valid. Contoh: 0812-3456-7890.');

            return self::FAILURE;
        }

        $password = $this->option('password') ?: $this->secret('Kata sandi untuk panel admin (min. 8 karakter)');
        if (! is_string($password) || strlen($password) < 8) {
            $this->error('Kata sandi wajib diisi, minimal 8 karakter.');

            return self::FAILURE;
        }

        $user = User::firstOrNew(['phone' => $phone]);
        $existed = $user->exists;
        $user->forceFill([
            'name' => $this->argument('name'),
            'role' => UserRole::Admin,
            'password' => $password,
            'phone_verified_at' => $user->phone_verified_at ?? now(),
        ])->save();

        AuditLog::record(null, 'admin.created', $user, ['phone' => $phone, 'existing_account' => $existed]);
        $this->info(($existed ? 'Akun yang ada dijadikan admin: ' : 'Admin dibuat: ')."{$user->name} ({$phone}). Masuk di /admin dengan nomor HP dan kata sandi tadi.");

        return self::SUCCESS;
    }
}
