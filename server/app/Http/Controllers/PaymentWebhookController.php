<?php

namespace App\Http\Controllers;

use App\Payments\InvalidWebhook;
use App\Payments\PaymentGateway;
use App\Payments\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

class PaymentWebhookController extends Controller
{
    /** Publik tanpa auth: satu-satunya penjaga adalah tanda tangan yang diverifikasi gateway. */
    public function handle(Request $request, PaymentGateway $gateway, PaymentService $payments): JsonResponse
    {
        $raw = $request->getContent();
        $headers = array_map(fn (array $v) => (string) ($v[0] ?? ''), $request->headers->all());

        if (! $gateway->verifyWebhookSignature($raw, $headers)) {
            Log::warning('payments.webhook_bad_signature', ['ip' => $request->ip()]);

            return response()->json(['error' => 'invalid_signature'], 401);
        }

        try {
            $event = $gateway->parseWebhook($raw);
        } catch (InvalidWebhook) {
            return response()->json(['error' => 'invalid_payload'], 422);
        }

        $result = $payments->applyWebhook($event);

        if ($result === 'unknown' || $result === 'amount_mismatch') {
            Log::error('payments.webhook_rejected', ['result' => $result, 'reference' => $event->reference, 'event_id' => $event->eventId]);

            return response()->json(['error' => $result === 'unknown' ? 'payment_not_found' : 'amount_mismatch'], $result === 'unknown' ? 404 : 422);
        }

        return response()->json(['ok' => true, 'result' => $result]);
    }
}
