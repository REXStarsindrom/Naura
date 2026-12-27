<?php

namespace App\Console\Commands;

use App\Enums\PatunganStatus;
use App\Enums\PaymentMethod;
use App\Models\Participation;
use App\Models\Patungan;
use App\Services\WalletService;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

#[Signature('patungan:close-expired')]
#[Description('Tutup patungan yang lewat deadline: kuota penuh jadi fulfilled, sisanya batal dan dana dikembalikan')]
class ClosePatunganExpired extends Command
{
    public function handle(WalletService $wallets): int
    {
        $closed = 0;

        Patungan::where('status', PatunganStatus::Open->value)
            ->where('closes_at', '<=', now())
            ->pluck('id')
            ->each(function (string $id) use ($wallets, &$closed) {
                DB::transaction(function () use ($id, $wallets, &$closed) {
                    $patungan = Patungan::whereKey($id)->lockForUpdate()->first();
                    if ($patungan === null || $patungan->status !== PatunganStatus::Open) {
                        return;
                    }

                    if ($patungan->remaining() === 0) {
                        $patungan->update(['status' => PatunganStatus::Fulfilled]);
                    } else {
                        $patungan->update(['status' => PatunganStatus::Cancelled]);
                        Participation::where('patungan_id', $id)
                            ->whereIn('status', [Participation::HELD, Participation::PENDING_COD])
                            ->each(function (Participation $p) use ($wallets) {
                                // Hanya wallet yang pernah didebit. COD batal tanpa kredit: tidak ada uang yang perlu kembali.
                                if ($p->payment_method === PaymentMethod::Wallet && $p->status === Participation::HELD) {
                                    $wallets->credit($p->user()->firstOrFail(), $p->amount, 'refund', $p);
                                    $p->update(['status' => Participation::REFUNDED]);
                                } elseif ($p->payment_method === PaymentMethod::Cod && $p->status === Participation::PENDING_COD) {
                                    $p->update(['status' => Participation::CANCELLED]);
                                }
                            });
                    }
                    $closed++;
                });
            });

        $this->info("Patungan diproses: {$closed}");

        return self::SUCCESS;
    }
}
