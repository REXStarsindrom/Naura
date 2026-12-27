<?php

namespace App\Http\Controllers;

use App\Models\Product;
use App\Services\PrivateFileStore;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\ValidationException;

/** Katalog barang milik penjual (/seller/products) dan daftar barang aktif untuk warga (/products). */
class ProductController extends Controller
{
    /** GET /products: barang aktif dari semua penjual, untuk warga memilih barang saat membuka patungan. */
    public function catalog(): JsonResponse
    {
        return response()->json(Product::active()->with('user')->orderBy('name')->get()->map->toApi());
    }

    public function index(Request $request): JsonResponse
    {
        Gate::authorize('viewAny', Product::class);

        return response()->json(
            Product::with('user')->where('user_id', $request->user()->id)->latest('id')->get()->map->toApi()
        );
    }

    public function store(Request $request): JsonResponse
    {
        Gate::authorize('create', Product::class);

        $data = $this->validated($request);
        $product = Product::createOrFirst([
            'user_id' => $request->user()->id,
            'idempotency_key' => $this->idempotencyKey($request),
        ], [...$data, 'active' => $request->boolean('active', true)]);

        return response()->json($product->load('user')->toApi(), 201);
    }

    public function show(Product $product): JsonResponse
    {
        Gate::authorize('view', $product);

        return response()->json($product->load('user')->toApi());
    }

    public function update(Request $request, Product $product): JsonResponse
    {
        Gate::authorize('update', $product);

        $product->update($this->validated($request, $product));

        return response()->json($product->load('user')->toApi());
    }

    /** Barang yang pernah dipakai patungan tidak dihapus (pesanan masuk penjual bergantung padanya); nonaktifkan saja. */
    public function destroy(Product $product, PrivateFileStore $files): JsonResponse|Response
    {
        Gate::authorize('delete', $product);

        if ($product->patungans()->exists()) {
            return response()->json(['error' => 'product_in_use'], 409);
        }

        $product->delete();
        if ($product->image_path) {
            $files->delete($product->image_path);
        }

        return response()->noContent();
    }

    /** POST /seller/products/{product}/photo (multipart, field `photo`): ganti foto barang. */
    public function photo(Request $request, Product $product, PrivateFileStore $files): JsonResponse
    {
        Gate::authorize('update', $product);

        $request->validate(['photo' => ['required', 'file', 'mimes:jpg,jpeg,png,webp', 'max:4096']]);

        $old = $product->image_path;
        $product->update(['image_path' => $files->store($request->file('photo'), 'products')]);
        if ($old) {
            $files->delete($old);
        }

        return response()->json($product->load('user')->toApi());
    }

    /**
     * Saat membuat semua kolom wajib; saat mengubah cukup yang berubah, dan harga patungan
     * dicek terhadap harga normal gabungan (nilai baru, atau nilai tersimpan bila tidak dikirim).
     *
     * @return array<string, mixed>
     */
    private function validated(Request $request, ?Product $product = null): array
    {
        $need = $product === null ? 'required' : 'sometimes';
        $price = [$need, 'integer', 'min:1', 'max:'.Product::MAX_PRICE];

        $data = $request->validate([
            'name' => [$need, 'string', 'min:2', 'max:60'],
            'unit' => [$need, 'string', 'min:1', 'max:12'],
            'normal_price' => $price,
            'group_price' => $price,
            'active' => ['sometimes', 'boolean'],
        ]);

        $normal = (int) ($data['normal_price'] ?? $product?->normal_price);
        $group = (int) ($data['group_price'] ?? $product?->group_price);
        if ($group >= $normal) {
            throw ValidationException::withMessages(['group_price' => 'Harga patungan harus lebih kecil dari harga normal.']);
        }

        return $data;
    }
}
