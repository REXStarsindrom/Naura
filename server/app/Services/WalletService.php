<?php

namespace App\Services;

use App\Exceptions\InsufficientBalance;
use App\Models\User;
use App\Models\Wallet;
use App\Models\WalletEntry;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\DB;

class WalletService
{
    public function balance(User $user): int
    {
        return (int) $this->walletFor($user)->entries()->sum('amount');
    }

    public function credit(User $user, int $amount, string $kind, ?Model $ref = null): WalletEntry
    {
        return $this->walletFor($user)->entries()->create($this->row($amount, $kind, $ref));
    }

    /** @throws InsufficientBalance */
    public function debit(User $user, int $amount, string $kind, ?Model $ref = null): WalletEntry
    {
        return DB::transaction(function () use ($user, $amount, $kind, $ref) {
            $wallet = $this->walletFor($user);
            // Kunci baris dompet supaya dua debit bersamaan tidak sama-sama lolos cek saldo.
            Wallet::whereKey($wallet->id)->lockForUpdate()->first();

            $balance = (int) $wallet->entries()->sum('amount');
            if ($balance < $amount) {
                throw new InsufficientBalance($balance, $amount);
            }

            return $wallet->entries()->create($this->row(-$amount, $kind, $ref));
        });
    }

    private function walletFor(User $user): Wallet
    {
        return Wallet::firstOrCreate(['user_id' => $user->id]);
    }

    private function row(int $amount, string $kind, ?Model $ref): array
    {
        return [
            'amount' => $amount,
            'kind' => $kind,
            'ref_type' => $ref ? class_basename($ref) : null,
            'ref_id' => $ref?->getKey(),
        ];
    }
}
