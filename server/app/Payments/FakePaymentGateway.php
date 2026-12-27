<?php

namespace App\Payments;

/**
 * Penyedia palsu untuk lokal dan test. Webhook-nya JSON
 * {"event_id","reference","status":"paid|failed|expired","amount"} bertanda tangan
 * HMAC-SHA256 (hex) atas isi mentah di header X-Fake-Signature, kuncinya PAYMENT_WEBHOOK_SECRET.
 */
class FakePaymentGateway implements PaymentGateway
{
    public function __construct(private readonly string $secret) {}

    public function createCharge(string $reference, int $amount, string $channel): Charge
    {
        return new Charge(
            providerRef: 'fake-'.$reference,
            expiresAt: now()->addHour(),
            instructions: ['type' => 'fake', 'channel' => $channel, 'note' => 'Pembayaran simulasi, tanpa penyedia nyata.'],
        );
    }

    public function verifyWebhookSignature(string $rawBody, array $headers): bool
    {
        // Rahasia kosong berarti belum dikonfigurasi: tolak semuanya, jangan pernah menerima tanda tangan kosong.
        if ($this->secret === '') {
            return false;
        }

        $given = $headers['x-fake-signature'] ?? '';

        return $given !== '' && hash_equals($this->sign($rawBody), $given);
    }

    public function parseWebhook(string $rawBody): WebhookEvent
    {
        $d = json_decode($rawBody, true);

        if (! is_array($d)
            || ! is_string($d['event_id'] ?? null) || $d['event_id'] === ''
            || ! is_string($d['reference'] ?? null) || $d['reference'] === ''
            || ! in_array($d['status'] ?? null, ['paid', 'failed', 'expired'], true)
            || ! is_int($d['amount'] ?? null) || $d['amount'] < 1) {
            throw new InvalidWebhook('payload webhook tidak valid');
        }

        return new WebhookEvent($d['event_id'], $d['reference'], $d['status'], $d['amount']);
    }

    /** Dipakai test dan simulasi lokal untuk membuat webhook yang sah. */
    public function sign(string $rawBody): string
    {
        return hash_hmac('sha256', $rawBody, $this->secret);
    }
}
