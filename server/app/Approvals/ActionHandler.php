<?php

namespace App\Approvals;

interface ActionHandler
{
    /** Aturan validasi bentuk payload saat usulan dibuat. */
    public function rules(): array;

    /**
     * Teks bahasa manusia untuk warga yang memutuskan, dari data terkini.
     *
     * @return array{title: string, summary: string}
     */
    public function describe(array $payload): array;

    /**
     * Jalankan aksinya. Dipanggil job di dalam transaksi dengan baris approval terkunci.
     * Kondisi yang tidak lagi memenuhi syarat dilaporkan dengan melempar ActionFailed
     * (pesannya tampil ke penerima), dan semua perubahan transaksi dibatalkan.
     *
     * @return array<string, mixed> hasil ringkas yang dicatat di approvals.result dan audit_logs
     *
     * @throws ActionFailed
     */
    public function execute(array $payload): array;
}
