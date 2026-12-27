<?php

namespace Tests\Feature;

use App\Enums\UserRole;
use App\Models\Participation;
use App\Models\Patungan;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Concerns\MakesSellers;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class OpenPatunganTest extends TestCase
{
    use MakesSellers, MakesUsers, RefreshDatabase;

    private Product $product; // normal 20000, saran 17000, penjual "Toko Berkah"

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        Carbon::setTestNow(Carbon::parse('2026-12-28 10:00:00', 'UTC'));
        $this->product = $this->product($this->penjual());
    }

    private function body(array $override = []): array
    {
        return [
            'product_id' => $this->product->id,
            'target_qty' => 20,
            'group_price' => 17000,
            'closes_at' => now()->addDays(3)->toIso8601String(),
            ...$override,
        ];
    }

    private function open(array $override = [], ?string $key = null)
    {
        return $this->postJson('/api/v1/patungan', $this->body($override), ['Idempotency-Key' => $key ?? Str::random(32)]);
    }

    // ---------- hak akses ----------

    public function test_it_needs_a_token(): void
    {
        $this->open()->assertUnauthorized();
    }

    #[DataProvider('otherRoles')]
    public function test_only_warga_can_open_a_patungan(UserRole $role): void
    {
        Sanctum::actingAs(User::factory()->role($role)->create(['rt_id' => $this->rtId()]));
        $before = Patungan::count();

        $this->open()->assertForbidden();

        $this->assertSame($before, Patungan::count());
    }

    public static function otherRoles(): array
    {
        return ['penjual' => [UserRole::Penjual], 'mitra antar' => [UserRole::MitraAntar], 'admin' => [UserRole::Admin]];
    }

    public function test_a_warga_without_an_rt_is_403_with_a_reason(): void
    {
        Sanctum::actingAs(User::factory()->create(['rt_id' => null]));
        $before = Patungan::count();

        $this->open()->assertForbidden()->assertJsonPath('message', 'Pilih RT di Profil dulu sebelum membuka patungan.');

        $this->assertSame($before, Patungan::count());
    }

    // ---------- berhasil ----------

    public function test_it_creates_an_open_patungan_in_the_users_rt_copied_from_the_product(): void
    {
        $user = $this->warga(0, $this->rtId('RT 06 / RW 03'));
        Sanctum::actingAs($user);

        $response = $this->open()->assertCreated();

        $response->assertJsonStructure([
            'id', 'rt_id', 'product_id', 'name', 'seller', 'unit', 'normal_price', 'group_price',
            'collected_qty', 'target_qty', 'status', 'closes_at', 'pickup_place', 'pickup_time',
        ]);
        $this->assertSame($this->rtId('RT 06 / RW 03'), $response->json('rt_id'));
        $this->assertSame($this->product->id, $response->json('product_id'));
        $this->assertSame('Beras Pandan Wangi', $response->json('name'));
        $this->assertSame('Toko Berkah', $response->json('seller'));
        $this->assertSame('kg', $response->json('unit'));
        $this->assertSame(20000, $response->json('normal_price'));
        $this->assertSame(17000, $response->json('group_price'));
        $this->assertSame(0, $response->json('collected_qty'));
        $this->assertSame(20, $response->json('target_qty'));
        $this->assertSame('open', $response->json('status'));
        $this->assertSame('Posko RT 06', $response->json('pickup_place'));
        $this->assertSame('Jadwal menyusul', $response->json('pickup_time'));
        $this->assertSame($user->id, Patungan::findOrFail($response->json('id'))->opener_id);
    }

    public function test_the_rt_is_taken_from_the_token_not_from_the_body(): void
    {
        Sanctum::actingAs($this->warga(0, $this->rtId('RT 05 / RW 03')));

        $id = $this->open(['rt_id' => $this->rtId('RT 04 / RW 03'), 'opener_id' => 999, 'status' => 'fulfilled', 'collected_qty' => 20])
            ->assertCreated()->json('id');

        $patungan = Patungan::findOrFail($id);
        $this->assertSame($this->rtId('RT 05 / RW 03'), $patungan->rt_id);
        $this->assertNotSame(999, $patungan->opener_id);
        $this->assertSame(0, $patungan->collected_qty);
    }

    public function test_pickup_details_can_be_given(): void
    {
        Sanctum::actingAs($this->warga());

        $this->open(['pickup_place' => 'Rumah Bu Sari', 'pickup_time' => 'Minggu, 08.00'])
            ->assertCreated()->assertJsonPath('pickup_place', 'Rumah Bu Sari')->assertJsonPath('pickup_time', 'Minggu, 08.00');
    }

    public function test_the_new_patungan_shows_up_for_neighbours_in_the_same_rt_only(): void
    {
        Sanctum::actingAs($this->warga(0, $this->rtId('RT 05 / RW 03')));
        $id = $this->open()->assertCreated()->json('id');

        Sanctum::actingAs($this->warga(0, $this->rtId('RT 05 / RW 03')));
        $this->assertContains($id, array_column($this->getJson('/api/v1/patungan')->json(), 'id'));
        $this->getJson("/api/v1/patungan/{$id}")->assertOk();

        Sanctum::actingAs($this->warga(0, $this->rtId('RT 04 / RW 03')));
        $this->assertNotContains($id, array_column($this->getJson('/api/v1/patungan')->json(), 'id'));
        $this->getJson("/api/v1/patungan/{$id}")->assertNotFound();
    }

    public function test_two_patungan_from_the_same_product_get_different_ids(): void
    {
        Sanctum::actingAs($this->warga());

        $a = $this->open()->assertCreated()->json('id');
        $b = $this->open()->assertCreated()->json('id');

        $this->assertNotSame($a, $b);
        $this->assertStringStartsWith('beras-pandan-wangi-', $a);
    }

    // ---------- idempotensi: sinyal putus setelah server menyimpan, lalu warga mencoba lagi ----------

    public function test_a_retry_with_the_same_key_returns_the_same_patungan(): void
    {
        Sanctum::actingAs($this->warga());
        $before = Patungan::count();

        $first = $this->open(key: 'kunci-yang-sama')->assertCreated()->json();
        $this->travel(15)->seconds();
        $second = $this->open(key: 'kunci-yang-sama')->assertCreated()->json();

        $this->assertSame($first, $second);
        $this->assertSame($before + 1, Patungan::count());
    }

    public function test_the_same_key_from_another_warga_is_a_different_patungan(): void
    {
        Sanctum::actingAs($this->warga());
        $a = $this->open(key: 'kunci-yang-sama')->json('id');
        Sanctum::actingAs($this->warga());
        $b = $this->open(key: 'kunci-yang-sama')->assertCreated()->json('id');

        $this->assertNotSame($a, $b);
    }

    public function test_the_key_is_required_and_never_leaves_the_server(): void
    {
        Sanctum::actingAs($this->warga());

        $this->postJson('/api/v1/patungan', $this->body())->assertJsonValidationErrors('idempotency_key');
        $id = $this->open(key: 'kunci-rahasia')->assertJsonMissingPath('idempotency_key')->json('id');
        $this->getJson("/api/v1/patungan/{$id}")->assertOk()->assertJsonMissingPath('idempotency_key');
        $this->assertStringNotContainsString('kunci-rahasia', $this->getJson('/api/v1/patungan')->content());
    }

    public function test_a_neighbour_can_join_the_new_patungan_at_the_chosen_price(): void
    {
        Sanctum::actingAs($this->warga());
        $id = $this->open(['group_price' => 16500])->assertCreated()->json('id');

        $neighbour = $this->warga(100000);
        Sanctum::actingAs($neighbour);
        $this->postJson("/api/v1/patungan/{$id}/join", ['qty' => 3], ['Idempotency-Key' => 'kunci-12345678'])
            ->assertOk()->assertJsonPath('participation.amount', 49500)->assertJsonPath('patungan.collected_qty', 3);

        $this->assertSame(1, Participation::where('patungan_id', $id)->count());
    }

    public function test_closes_at_is_stored_in_the_app_timezone_whatever_offset_the_client_sends(): void
    {
        $original = date_default_timezone_get();
        date_default_timezone_set('Asia/Jakarta');
        config(['app.timezone' => 'Asia/Jakarta']);
        Sanctum::actingAs($this->warga());

        try {
            // Tiga cara menulis instan yang sama: 31 Des 2026, 20.00 WIB.
            foreach (['2026-12-31T13:00:00Z', '2026-12-31T20:00:00+07:00', '2026-12-31T08:00:00-05:00'] as $sent) {
                $response = $this->open(['closes_at' => $sent])->assertCreated();

                $this->assertSame('2026-12-31 20:00:00', DB::table('patungans')->where('id', $response->json('id'))->value('closes_at'), $sent);
                $this->assertSame('2026-12-31T13:00:00.000000Z', $response->json('closes_at'), $sent);
            }
        } finally {
            date_default_timezone_set($original);
        }
    }

    public function test_the_app_style_utc_timestamp_with_millis_is_accepted(): void
    {
        Sanctum::actingAs($this->warga());

        $this->open(['closes_at' => '2026-12-30T13:00:00.000Z'])->assertCreated();
    }

    // ---------- validasi ----------

    /** @return array<string, array{0: array<string, mixed>, 1: string}> */
    public static function invalid(): array
    {
        return [
            'tanpa produk' => [['product_id' => null], 'product_id'],
            'produk tidak ada' => [['product_id' => 99999], 'product_id'],
            'produk teks' => [['product_id' => 'beras'], 'product_id'],
            'target nol' => [['target_qty' => 0], 'target_qty'],
            'target satu' => [['target_qty' => 1], 'target_qty'],
            'target terlalu besar' => [['target_qty' => 501], 'target_qty'],
            'target teks' => [['target_qty' => 'banyak'], 'target_qty'],
            'target desimal' => [['target_qty' => 2.5], 'target_qty'],
            'harga nol' => [['group_price' => 0], 'group_price'],
            'harga negatif' => [['group_price' => -1000], 'group_price'],
            'harga sama dengan normal' => [['group_price' => 20000], 'group_price'],
            'harga di atas normal' => [['group_price' => 25000], 'group_price'],
            'harga teks' => [['group_price' => 'murah'], 'group_price'],
            'tanpa waktu tutup' => [['closes_at' => null], 'closes_at'],
            'waktu tutup bukan tanggal' => [['closes_at' => 'besok pagi'], 'closes_at'],
            'sudah lewat' => [['closes_at' => '2026-12-27T10:00:00Z'], 'closes_at'],
            'kurang dari 1 jam' => [['closes_at' => '2026-12-28T10:59:00Z'], 'closes_at'],
            'lebih dari 14 hari' => [['closes_at' => '2027-01-11T10:01:00Z'], 'closes_at'],
            'tempat ambil terlalu panjang' => [['pickup_place' => 'x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x-x'], 'pickup_place'],
        ];
    }

    #[DataProvider('invalid')]
    public function test_it_rejects_invalid_input_and_creates_nothing(array $override, string $field): void
    {
        Sanctum::actingAs($this->warga());
        $before = Patungan::count();

        $this->open($override)->assertUnprocessable()->assertJsonValidationErrors($field);

        $this->assertSame($before, Patungan::count());
    }

    public function test_an_inactive_product_cannot_be_opened(): void
    {
        $this->product->update(['active' => false]);
        Sanctum::actingAs($this->warga());

        $this->open()->assertUnprocessable()
            ->assertJsonValidationErrors(['product_id' => 'Barang ini sudah tidak tersedia. Pilih barang lain.']);
    }

    public function test_the_boundaries_are_inclusive(): void
    {
        Sanctum::actingAs($this->warga());

        $this->open(['target_qty' => 2, 'group_price' => 1, 'closes_at' => '2026-12-28T11:00:00Z'])->assertCreated();
        $this->open(['target_qty' => 500, 'group_price' => 19999, 'closes_at' => '2027-01-11T10:00:00Z'])->assertCreated();
    }

    public function test_it_is_throttled(): void
    {
        Sanctum::actingAs($this->warga());

        for ($i = 0; $i < 10; $i++) {
            $this->open()->assertCreated();
        }
        $this->open()->assertStatus(429);
    }
}
