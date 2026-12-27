<?php

namespace App\Http\Controllers;

use App\Enums\PatunganStatus;
use App\Http\Requests\OpenPatunganRequest;
use App\Models\Patungan;
use App\Models\Product;
use App\Models\Rt;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Str;

class OpenPatunganController extends Controller
{
    /**
     * Nama, satuan, harga normal, dan nama penjual disalin dari barang ke patungan (patungan lama
     * tidak bergantung pada perubahan barang). RT dan pembuka selalu dari token, bukan dari body.
     * Tempat ambil bawaan = posko RT; jam ambil menyusul sampai ada jadwal.
     * Kunci idempotensi yang sama mengembalikan patungan yang sama, juga bila dua request datang berbarengan.
     */
    public function __invoke(OpenPatunganRequest $request): JsonResponse
    {
        $user = $request->user();
        $product = Product::with('user')->findOrFail($request->integer('product_id'));
        $rt = Rt::findOrFail($user->rt_id);

        $patungan = Patungan::createOrFirst([
            'opener_id' => $user->id,
            'idempotency_key' => $this->idempotencyKey($request),
        ], [
            'id' => $this->newId($product),
            'rt_id' => $rt->id,
            'product_id' => $product->id,
            'name' => $product->name,
            'seller' => $product->user->name ?: 'Penjual',
            'unit' => $product->unit,
            'normal_price' => $product->normal_price,
            'group_price' => $request->integer('group_price'),
            'collected_qty' => 0,
            'target_qty' => $request->integer('target_qty'),
            'status' => PatunganStatus::Open,
            'closes_at' => $request->closesAt(),
            'pickup_place' => $request->input('pickup_place') ?: $rt->posko_name,
            'pickup_time' => $request->input('pickup_time') ?: 'Jadwal menyusul',
        ]);

        return response()->json($patungan->fresh(), 201);
    }

    /** Id patungan berupa teks (`beras-1` di seed): nama barang + akhiran acak, dicek tidak bentrok. */
    private function newId(Product $product): string
    {
        $slug = Str::slug($product->name) ?: 'patungan';

        do {
            $id = $slug.'-'.Str::lower(Str::random(6));
        } while (Patungan::whereKey($id)->exists());

        return $id;
    }
}
