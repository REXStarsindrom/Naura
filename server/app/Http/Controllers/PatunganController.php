<?php

namespace App\Http\Controllers;

use App\Actions\JoinPatungan;
use App\Enums\PatunganStatus;
use App\Enums\PaymentMethod;
use App\Models\Patungan;
use App\Services\WalletService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class PatunganController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $items = Patungan::visibleTo($request->user())
            ->where('status', '!=', PatunganStatus::Cancelled->value)
            ->orderByRaw("CASE WHEN status = 'open' THEN 0 ELSE 1 END")
            ->orderBy('closes_at')
            ->get();

        return response()->json($items);
    }

    public function show(Request $request, string $id): JsonResponse
    {
        return response()->json(Patungan::visibleTo($request->user())->findOrFail($id));
    }

    public function join(Request $request, string $id, JoinPatungan $join, WalletService $wallets): JsonResponse
    {
        $qty = $request->validate([
            'qty' => ['required', 'integer', 'min:1', 'max:1000'],
            'payment_method' => ['sometimes', Rule::enum(PaymentMethod::class)],
        ])['qty'];
        $method = $request->enum('payment_method', PaymentMethod::class) ?? PaymentMethod::Wallet;

        [$participation, $patungan] = $join($request->user(), $id, (int) $qty, $this->idempotencyKey($request), $method);

        return response()->json([
            'participation' => $participation->only(['id', 'qty', 'amount', 'payment_method', 'status']),
            'patungan' => $patungan,
            'balance' => $wallets->balance($request->user()),
        ]);
    }
}
