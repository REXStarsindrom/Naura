<?php

namespace App\Http\Controllers;

use App\Services\WalletService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class WalletController extends Controller
{
    public function show(Request $request, WalletService $wallets): JsonResponse
    {
        return response()->json([
            'balance' => $wallets->balance($request->user()),
            'can_topup_simulated' => $this->simulatedTopupAllowed(),
        ]);
    }

    public function entries(Request $request, WalletService $wallets): JsonResponse
    {
        $wallets->balance($request->user()); // memastikan dompet ada

        return response()->json(
            $request->user()->wallet()->firstOrFail()->entries()->latest('id')->limit(50)->get()
        );
    }

    /** Top-up simulasi. Diganti pembayaran nyata di Fase 5. */
    public function topup(Request $request, WalletService $wallets): JsonResponse
    {
        abort_unless($this->simulatedTopupAllowed(), 404);

        $amount = $request->validate(['amount' => ['required', 'integer', 'min:1000', 'max:1000000']])['amount'];
        $wallets->credit($request->user(), (int) $amount, 'topup_simulated');

        return response()->json(['balance' => $wallets->balance($request->user())]);
    }

    private function simulatedTopupAllowed(): bool
    {
        return app()->environment(['local', 'testing']);
    }
}
