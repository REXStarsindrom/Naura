<?php

namespace Tests\Feature;

use App\Models\Participation;
use App\Models\Patungan;
use App\Models\User;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class PatunganApiTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    private function join(string $id, int|string|float|null $qty, ?string $key = 'key-'.'12345678'): \Illuminate\Testing\TestResponse
    {
        return $this->postJson(
            "/api/v1/patungan/{$id}/join",
            ['qty' => $qty],
            $key === null ? [] : ['Idempotency-Key' => $key],
        );
    }

    public function test_list_shows_only_the_users_rt(): void
    {
        Patungan::whereKey('telur-1')->update(['rt_id' => $this->rtId('RT 04 / RW 03')]);
        Sanctum::actingAs($this->warga());

        $ids = collect($this->getJson('/api/v1/patungan')->assertOk()->json())->pluck('id')->all();

        $this->assertEqualsCanonicalizing(['beras-1', 'minyak-1', 'gula-1'], $ids);
    }

    public function test_user_without_rt_sees_nothing(): void
    {
        Sanctum::actingAs(User::factory()->create(['rt_id' => null]));

        $this->getJson('/api/v1/patungan')->assertOk()->assertExactJson([]);
    }

    public function test_show_has_the_json_shape_the_app_reads(): void
    {
        Sanctum::actingAs($this->warga());

        $response = $this->getJson('/api/v1/patungan/gula-1')->assertOk();

        $response->assertJsonStructure([
            'id', 'rt_id', 'name', 'seller', 'unit', 'normal_price', 'group_price',
            'collected_qty', 'target_qty', 'status', 'closes_at', 'pickup_place', 'pickup_time',
        ]);
        $this->assertSame(17500, $response->json('normal_price'));
        $this->assertSame(8, $response->json('collected_qty'));
        $this->assertSame('open', $response->json('status'));
    }

    public function test_other_rt_and_unknown_ids_are_404(): void
    {
        Patungan::whereKey('telur-1')->update(['rt_id' => $this->rtId('RT 04 / RW 03')]);
        Sanctum::actingAs($this->warga(200000));

        $this->getJson('/api/v1/patungan/telur-1')->assertNotFound();
        $this->getJson('/api/v1/patungan/xyz')->assertNotFound();
        $this->join('telur-1', 1)->assertNotFound();
        $this->join('xyz', 1)->assertNotFound();
    }

    public function test_join_records_the_participation_and_debits_the_wallet(): void
    {
        $user = $this->warga(200000);
        Sanctum::actingAs($user);

        $this->join('gula-1', 3) // 3 x Rp15.500
            ->assertOk()
            ->assertJsonPath('participation.qty', 3)
            ->assertJsonPath('participation.amount', 46500)
            ->assertJsonPath('patungan.collected_qty', 11)
            ->assertJsonPath('balance', 153500);

        $this->assertSame(1, Participation::where('user_id', $user->id)->count());
    }

    public function test_filling_the_last_kilos_marks_it_fulfilled(): void
    {
        Sanctum::actingAs($this->warga(200000));

        $this->join('gula-1', 7)->assertOk()->assertJsonPath('patungan.status', 'fulfilled');

        $this->join('gula-1', 1, 'another-key-1')->assertStatus(409)->assertExactJson(['error' => 'patungan_closed']);
    }

    public function test_join_over_remaining_is_409_and_changes_nothing(): void
    {
        $user = $this->warga(200000);
        Sanctum::actingAs($user);

        $this->join('gula-1', 10) // gula 8/15, sisa 7
            ->assertStatus(409)
            ->assertExactJson(['error' => 'quota_exceeded', 'remaining' => 7]);

        $this->assertSame(8, Patungan::find('gula-1')->collected_qty);
        $this->assertSame(0, Participation::count());
        $this->assertSame(200000, app(WalletService::class)->balance($user));
    }

    public function test_not_enough_balance_is_422_and_rolls_everything_back(): void
    {
        $user = $this->warga(10000);
        Sanctum::actingAs($user);

        $this->join('gula-1', 2)
            ->assertStatus(422)
            ->assertExactJson(['error' => 'insufficient_balance', 'balance' => 10000, 'needed' => 31000]);

        $this->assertSame(8, Patungan::find('gula-1')->collected_qty);
        $this->assertSame(0, Participation::count());
        $this->assertSame(10000, app(WalletService::class)->balance($user));
    }

    public function test_quota_error_wins_over_balance_error(): void
    {
        $user = $this->warga(10000); // saldo kurang DAN jumlah melebihi sisa
        Sanctum::actingAs($user);

        $this->join('gula-1', 10)
            ->assertStatus(409)
            ->assertExactJson(['error' => 'quota_exceeded', 'remaining' => 7]);

        $this->assertSame(8, Patungan::find('gula-1')->collected_qty);
    }

    public function test_join_after_the_deadline_is_rejected(): void
    {
        Patungan::whereKey('gula-1')->update(['closes_at' => now()->subMinute()]);
        Sanctum::actingAs($this->warga(200000));

        $this->join('gula-1', 1)->assertStatus(409)->assertExactJson(['error' => 'patungan_closed']);

        $this->assertSame(8, Patungan::find('gula-1')->collected_qty);
    }

    public function test_same_idempotency_key_joins_and_charges_once(): void
    {
        $user = $this->warga(200000);
        Sanctum::actingAs($user);

        $first = $this->join('gula-1', 2, 'retry-key-0001')->assertOk();
        $second = $this->join('gula-1', 2, 'retry-key-0001')->assertOk();

        $this->assertSame('held', $first->json('participation.status'));
        $this->assertSame($first->json('participation'), $second->json('participation'));
        $this->assertSame($first->json('balance'), $second->json('balance'));
        $this->assertSame(10, Patungan::find('gula-1')->collected_qty);
        $this->assertSame(200000 - 31000, app(WalletService::class)->balance($user));
        $this->assertSame(1, Participation::count());
    }

    public function test_different_keys_are_separate_joins(): void
    {
        Sanctum::actingAs($this->warga(200000));

        $this->join('gula-1', 1, 'key-aaaaaaaa')->assertOk();
        $this->join('gula-1', 1, 'key-bbbbbbbb')->assertOk();

        $this->assertSame(10, Patungan::find('gula-1')->collected_qty);
    }

    public function test_idempotency_key_is_required(): void
    {
        Sanctum::actingAs($this->warga(200000));

        $this->join('gula-1', 1, null)->assertStatus(422);
        $this->join('gula-1', 1, 'short')->assertStatus(422);
        $this->assertSame(8, Patungan::find('gula-1')->collected_qty);
    }

    #[DataProvider('invalidQty')]
    public function test_invalid_qty_is_422(int|string|float|null $qty): void
    {
        Sanctum::actingAs($this->warga(200000));

        $this->join('gula-1', $qty)->assertStatus(422);
        $this->assertSame(8, Patungan::find('gula-1')->collected_qty);
    }

    public static function invalidQty(): array
    {
        return [[0], [-1], ['abc'], [1.5], [null]];
    }

    public function test_try_join_is_all_or_nothing(): void
    {
        $this->assertTrue(Patungan::tryJoin('gula-1', 5));
        $this->assertFalse(Patungan::tryJoin('gula-1', 5)); // sisa 2
        $this->assertTrue(Patungan::tryJoin('gula-1', 2));
        $this->assertSame(15, Patungan::find('gula-1')->collected_qty);
    }

    public function test_join_is_rate_limited(): void
    {
        Patungan::whereKey('beras-1')->update(['target_qty' => 100000]);
        Sanctum::actingAs($this->warga(10000000));

        for ($i = 0; $i < 10; $i++) {
            $this->join('beras-1', 1, "rate-key-{$i}00")->assertOk();
        }

        $this->join('beras-1', 1, 'rate-key-over')->assertStatus(429);
    }

    public function test_my_participations_only_lists_my_own(): void
    {
        $me = $this->warga(200000);
        $other = $this->warga(200000);

        Sanctum::actingAs($other);
        $this->join('beras-1', 1, 'other-key-001')->assertOk();

        Sanctum::actingAs($me);
        $this->join('gula-1', 2, 'my-key-00001')->assertOk();

        $list = $this->getJson('/api/v1/me/participations')->assertOk()->json();

        $this->assertCount(1, $list);
        $this->assertSame('gula-1', $list[0]['patungan']['id']);
        $this->assertSame(31000, $list[0]['amount']);
    }
}
