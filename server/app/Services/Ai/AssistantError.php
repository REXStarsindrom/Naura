<?php

namespace App\Services\Ai;

use Illuminate\Http\JsonResponse;
use RuntimeException;

/** Galat asisten yang aman ditampilkan ke pengguna: kode tetap, pesan ramah, tanpa detail hulu. */
class AssistantError extends RuntimeException
{
    private function __construct(public readonly string $errorCode, string $message, public readonly int $status)
    {
        parent::__construct($message);
    }

    public static function notConfigured(): self
    {
        return new self('AI_NOT_CONFIGURED', 'Asisten belum diaktifkan di server.', 503);
    }

    public static function busy(): self
    {
        return new self('AI_BUSY', 'Asisten sedang sibuk. Coba lagi sebentar lagi.', 503);
    }

    public static function upstream(): self
    {
        return new self('AI_UPSTREAM_ERROR', 'Asisten sedang bermasalah. Coba lagi nanti.', 502);
    }

    public static function dailyLimit(): self
    {
        return new self('AI_DAILY_LIMIT', 'Batas pertanyaan hari ini sudah tercapai. Coba lagi besok.', 429);
    }

    public function render(): JsonResponse
    {
        return response()->json(['error' => $this->errorCode, 'message' => $this->getMessage()], $this->status);
    }

    /** Sudah dicatat oleh ChatAssistant tanpa isi percakapan; jangan dilaporkan ulang. */
    public function report(): void {}
}
