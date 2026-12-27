<?php

namespace App\Http\Controllers;

use App\Payments\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

class TopupIntentController extends Controller
{
    /** Buat tagihan top-up lewat gateway. Saldo baru naik setelah webhook paid, bukan di sini. */
    public function store(Request $request, PaymentService $payments): JsonResponse
    {
        $data = $request->validate([
            'amount' => ['required', 'integer', 'min:1000', 'max:1000000'],
            'channel' => ['sometimes', 'string', 'in:qris,va'],
        ]);

        try {
            $payment = $payments->createTopup($request->user(), (int) $data['amount'], $data['channel'] ?? 'qris');
        } catch (\Throwable $e) {
            Log::error('payments.topup_intent_failed', ['user_id' => $request->user()->id, 'error' => $e->getMessage()]);

            return response()->json(['error' => 'payment_provider_error'], 502);
        }

        return response()->json(['payment' => $payment->only([
            'id', 'reference', 'kind', 'channel', 'amount', 'status', 'instructions', 'expires_at',
        ])], 201);
    }
}
