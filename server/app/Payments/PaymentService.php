<?php

namespace App\Payments;

use App\Models\Payment;
use App\Models\User;
use App\Services\WalletService;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

class PaymentService
{
    public function __construct(
        private readonly PaymentGateway $gateway,
        private readonly WalletService $wallets,
    ) {}

    /** Tagihan top-up: baris pending dulu, lalu penyedia. Dompet baru bertambah saat webhook paid datang. */
    public function createTopup(User $user, int $amount, string $channel): Payment
    {
        $payment = Payment::create([
            'user_id' => $user->id,
            'provider' => (string) config('naura.payments.provider'),
            'reference' => 'NAURA-'.Str::upper(Str::ulid()),
            'kind' => 'topup',
            'channel' => $channel,
            'amount' => $amount,
            'status' => Payment::PENDING,
        ]);

        try {
            $charge = $this->gateway->createCharge($payment->reference, $amount, $channel);
        } catch (\Throwable $e) {
            $payment->update(['status' => Payment::FAILED]);
            throw $e;
        }

        $payment->update([
            'provider_ref' => $charge->providerRef,
            'expires_at' => $charge->expiresAt,
            'instructions' => $charge->instructions,
        ]);

        return $payment;
    }

    /**
     * Terapkan webhook yang tanda tangannya SUDAH diverifikasi. Idempoten: webhook paid yang sama
     * (atau event lain untuk pembayaran yang sama) mengkredit dompet tepat sekali, karena baris
     * payment dikunci dan `paid` tidak pernah berubah lagi.
     *
     * @return 'credited'|'duplicate'|'updated'|'ignored'|'unknown'|'amount_mismatch'
     */
    public function applyWebhook(WebhookEvent $event): string
    {
        return DB::transaction(function () use ($event) {
            $payment = Payment::where('reference', $event->reference)->lockForUpdate()->first();
            if ($payment === null) {
                return 'unknown';
            }

            // Jumlah dari penyedia harus sama dengan yang kita tagih; kalau tidak, jangan kredit apa pun.
            if ($event->amount !== $payment->amount) {
                return 'amount_mismatch';
            }

            if ($event->status === 'paid') {
                if ($payment->status === Payment::PAID) {
                    return 'duplicate';
                }
                $payment->update(['status' => Payment::PAID, 'paid_at' => now()]);
                $this->wallets->credit($payment->user()->firstOrFail(), $payment->amount, 'topup', $payment);

                return 'credited';
            }

            // failed/expired hanya menutup tagihan yang masih pending; yang sudah paid atau ditutup dibiarkan.
            if ($payment->status === Payment::PENDING) {
                $payment->update(['status' => $event->status]);

                return 'updated';
            }

            return 'ignored';
        });
    }
}
