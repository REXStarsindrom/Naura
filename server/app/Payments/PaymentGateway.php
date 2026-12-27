<?php

namespace App\Payments;

/**
 * Batas antara NAURA dan penyedia bayar. Penyedia nyata (Midtrans atau Xendit, belum dipilih)
 * cukup mengimplementasikan tiga metode ini; sisanya (tabel payments, kredit dompet,
 * idempotensi) ada di PaymentService dan tidak tahu penyedia mana yang dipakai.
 */
interface PaymentGateway
{
    /** Minta penyedia membuat tagihan. $reference milik NAURA dan akan kembali di webhook. */
    public function createCharge(string $reference, int $amount, string $channel): Charge;

    /**
     * Cek tanda tangan webhook terhadap isi mentah request. WAJIB dipanggil sebelum isinya dipercaya.
     *
     * @param  array<string, string>  $headers  nama header huruf kecil => nilai
     */
    public function verifyWebhookSignature(string $rawBody, array $headers): bool;

    /** @throws InvalidWebhook isi tidak bisa dipahami */
    public function parseWebhook(string $rawBody): WebhookEvent;
}
