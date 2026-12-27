<?php

namespace App\Http\Controllers;

use App\Models\Participation;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ParticipationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $items = Participation::with('patungan')
            ->where('user_id', $request->user()->id)
            ->latest('id')
            ->get()
            ->map(fn (Participation $p) => [
                'id' => $p->id,
                'qty' => $p->qty,
                'amount' => $p->amount,
                'payment_method' => $p->payment_method,
                'status' => $p->status,
                'created_at' => $p->created_at,
                'patungan' => $p->patungan,
            ]);

        return response()->json($items);
    }
}
