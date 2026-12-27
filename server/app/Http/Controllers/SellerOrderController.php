<?php

namespace App\Http\Controllers;

use App\Models\Participation;
use App\Models\Patungan;
use App\Models\Product;
use App\Models\Rt;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class SellerOrderController extends Controller
{
    /**
     * Pesanan masuk: partisipasi warga pada patungan yang dibuat dari barang penjual ini, terbaru dulu.
     * Patungan tanpa barang (seed lama) dan barang penjual lain tidak pernah muncul.
     * shortcut: tanpa paginasi, tambahkan kursor bila satu penjual punya ratusan pesanan.
     */
    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewOrders', Product::class);

        $patunganIds = Patungan::select('id')->whereIn('product_id', Product::select('id')->where('user_id', $request->user()->id));
        $rts = Rt::pluck('name', 'id');

        $orders = Participation::with(['user:id,name', 'patungan'])
            ->whereIn('patungan_id', $patunganIds)
            ->latest('id')
            ->get()
            ->map(fn (Participation $p) => [
                'id' => $p->id,
                'qty' => $p->qty,
                'amount' => $p->amount,
                'status' => $p->status,
                'created_at' => $p->created_at,
                'buyer' => $p->user->name,
                'patungan' => [
                    'id' => $p->patungan->id,
                    'name' => $p->patungan->name,
                    'unit' => $p->patungan->unit,
                    'status' => $p->patungan->status,
                    'closes_at' => $p->patungan->closes_at,
                    'collected_qty' => $p->patungan->collected_qty,
                    'target_qty' => $p->patungan->target_qty,
                    'rt' => $rts[$p->patungan->rt_id] ?? '',
                ],
            ]);

        return response()->json($orders);
    }
}
