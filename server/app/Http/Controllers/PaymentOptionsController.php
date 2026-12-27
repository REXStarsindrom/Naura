<?php

namespace App\Http\Controllers;

use App\Enums\PaymentMethod;
use App\Models\Patungan;
use App\Payments\CodPolicy;
use App\Services\WalletService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class PaymentOptionsController extends Controller
{
    /**
     * Metode bayar yang bisa dipakai user ini SEKARANG untuk qty tertentu, beserta alasan dan angka batasnya.
     * App hanya boleh menawarkan yang available; server tetap menegakkan lagi saat join.
     */
    public function show(Request $request, string $id, CodPolicy $cod, WalletService $wallets): JsonResponse
    {
        $qty = (int) ($request->validate(['qty' => ['sometimes', 'integer', 'min:1', 'max:1000']])['qty'] ?? 1);

        $user = $request->user();
        $patungan = Patungan::visibleTo($user)->findOrFail($id);
        $amount = $patungan->totalFor($qty);
        $balance = $wallets->balance($user);
        $violation = $cod->violation($user, $patungan, $amount);

        return response()->json([
            'patungan_id' => $patungan->id,
            'qty' => $qty,
            'amount' => $amount,
            'balance' => $balance,
            'methods' => [
                [
                    'method' => PaymentMethod::Wallet->value,
                    'available' => $balance >= $amount,
                    'reason' => $balance >= $amount ? null : 'insufficient_balance',
                ],
                [
                    'method' => PaymentMethod::Cod->value,
                    'available' => $violation === null,
                    'reason' => $violation['error'] ?? null,
                ],
            ],
            'cod' => $cod->usage($user),
        ]);
    }
}
