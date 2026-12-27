<?php

namespace Tests\Feature;

use App\Actions\JoinPatungan;
use App\Models\Patungan;
use App\Models\Product;
use App\Models\User;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesSellers;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class SellerOrdersTest extends TestCase
{
    use MakesSellers, MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    /** Warga membuka patungan dari barang lalu tetangga bergabung lewat jalur join asli. */
    private function patunganFrom(Product $product, int $target = 10): string
    {
        Sanctum::actingAs($this->warga());

        return $this->postJson('/api/v1/patungan', [
            'product_id' => $product->id,
            'target_qty' => $target,
            'group_price' => $product->group_price,
            'closes_at' => now()->addDays(2)->toIso8601String(),
        ], ['Idempotency-Key' => Str::random(32)])->assertCreated()->json('id');
    }

    private function join(User $user, string $patunganId, int $qty, string $key): void
    {
        app(JoinPatungan::class)($user, $patunganId, $qty, $key);
    }

    public function test_the_seller_sees_orders_on_patungan_from_their_own_products_only(): void
    {
        $seller = $this->penjual('Toko Saya');
        $mine = $this->patunganFrom($this->product($seller, ['name' => 'Gula Pasir', 'unit' => 'kg']));
        $theirs = $this->patunganFrom($this->product($this->penjual('Toko Lain')));

        $sri = User::factory()->create(['name' => 'Sri', 'rt_id' => $this->rtId()]);
        $budi = $this->warga(100000);
        $budi->update(['name' => 'Budi']);
        app(WalletService::class)->credit($sri, 100000, 'topup_simulated');
        $this->join($sri, $mine, 2, 'kunci-sri-0001');
        $this->join($budi, $mine, 3, 'kunci-budi-001');
        $this->join($budi, $theirs, 1, 'kunci-budi-002');
        $this->join($budi, 'beras-1', 1, 'kunci-budi-003'); // patungan seed tanpa barang

        Sanctum::actingAs($seller);
        $rows = $this->getJson('/api/v1/seller/orders')->assertOk()->json();

        $this->assertCount(2, $rows);
        $this->assertSame(['Budi', 'Sri'], array_column($rows, 'buyer')); // terbaru dulu
        $this->assertSame([3, 2], array_column($rows, 'qty'));
        $this->assertSame($mine, $rows[0]['patungan']['id']);
        $this->assertEqualsCanonicalizing(
            ['id', 'qty', 'amount', 'status', 'created_at', 'buyer', 'patungan'],
            array_keys($rows[0]),
        );
        $this->assertEqualsCanonicalizing(
            ['id', 'name', 'unit', 'status', 'closes_at', 'collected_qty', 'target_qty', 'rt'],
            array_keys($rows[0]['patungan']),
        );
        $this->assertSame('Gula Pasir', $rows[0]['patungan']['name']);
        $this->assertSame('RT 05 / RW 03', $rows[0]['patungan']['rt']);
        $this->assertSame(5, $rows[0]['patungan']['collected_qty']);
        $this->assertSame(3 * 17000, $rows[0]['amount']);
        $this->assertSame('held', $rows[0]['status']);
    }

    public function test_the_buyers_phone_is_not_exposed(): void
    {
        $seller = $this->penjual();
        $id = $this->patunganFrom($this->product($seller));
        $buyer = $this->warga(50000);
        $this->join($buyer, $id, 1, 'kunci-buyer-01');

        Sanctum::actingAs($seller);
        $body = $this->getJson('/api/v1/seller/orders')->assertOk()->getContent();

        $this->assertStringNotContainsString($buyer->phone, $body);
    }

    public function test_a_seller_without_orders_gets_an_empty_list(): void
    {
        Sanctum::actingAs($this->penjual());

        $this->getJson('/api/v1/seller/orders')->assertOk()->assertExactJson([]);
    }

    public function test_orders_stay_after_the_patungan_is_cancelled_with_a_refunded_status(): void
    {
        $seller = $this->penjual();
        $id = $this->patunganFrom($this->product($seller));
        $this->join($this->warga(50000), $id, 1, 'kunci-batal-01');
        $this->travel(3)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();

        Sanctum::actingAs($seller);
        $rows = $this->getJson('/api/v1/seller/orders')->assertOk()->json();

        $this->assertCount(1, $rows);
        $this->assertSame('refunded', $rows[0]['status']);
        $this->assertSame('cancelled', $rows[0]['patungan']['status']);
        $this->assertSame(1, Patungan::where('product_id', '!=', null)->count());
    }
}
