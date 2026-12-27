<?php

namespace Tests\Feature;

use App\Models\Participation;
use App\Models\Patungan;
use App\Models\User;
use App\Models\WalletEntry;
use App\Payments\CodPolicy;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class CodJoinTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    private function join(string $id, int $qty, string $key, ?string $method = 'cod'): TestResponse
    {
        return $this->postJson(
            "/api/v1/patungan/{$id}/join",
            array_filter(['qty' => $qty, 'payment_method' => $method]),
            ['Idempotency-Key' => $key],
        );
    }

    /** Harga besar supaya batas Rp300.000 mudah dicapai. beras-1: Rp100.000, minyak-1: Rp100.001 per unit. */
    private function bigPrices(): void
    {
        Patungan::whereKey('beras-1')->update(['group_price' => 100000, 'target_qty' => 1000, 'collected_qty' => 0]);
        Patungan::whereKey('minyak-1')->update(['group_price' => 100001, 'target_qty' => 1000, 'collected_qty' => 0]);
    }

    public function test_cod_join_does_not_touch_the_wallet_but_takes_quota_and_is_recorded(): void
    {
        $user = $this->warga(5000);
        Sanctum::actingAs($user);
        $entriesBefore = WalletEntry::count();

        $this->join('gula-1', 2, 'cod-key-0001') // 2 x Rp15.500
            ->assertOk()
            ->assertJsonPath('participation.payment_method', 'cod')
            ->assertJsonPath('participation.status', 'pending_cod')
            ->assertJsonPath('participation.amount', 31000)
            ->assertJsonPath('patungan.collected_qty', 10)
            ->assertJsonPath('balance', 5000);

        $this->assertSame(5000, app(WalletService::class)->balance($user));
        $this->assertSame($entriesBefore, WalletEntry::count());
        $p = Participation::firstOrFail();
        $this->assertSame('cod', $p->payment_method->value);
        $this->assertSame(10, Patungan::find('gula-1')->collected_qty);
    }

    public function test_cod_works_with_an_empty_wallet_where_wallet_would_fail(): void
    {
        Sanctum::actingAs($this->warga(0));

        $this->join('gula-1', 1, 'wallet-key-01', 'wallet')->assertStatus(422)->assertJsonPath('error', 'insufficient_balance');
        $this->join('gula-1', 1, 'cod-key-0002')->assertOk();
    }

    public function test_default_and_explicit_wallet_still_debit_and_report_the_method(): void
    {
        $user = $this->warga(100000);
        Sanctum::actingAs($user);

        $this->join('gula-1', 1, 'default-key-1', null)
            ->assertOk()->assertJsonPath('participation.payment_method', 'wallet')->assertJsonPath('participation.status', 'held');
        $this->join('gula-1', 1, 'wallet-key-02', 'wallet')->assertOk();

        $this->assertSame(100000 - 31000, app(WalletService::class)->balance($user));
    }

    public function test_unknown_payment_method_is_422_and_changes_nothing(): void
    {
        Sanctum::actingAs($this->warga(100000));

        $this->join('gula-1', 1, 'bad-method-01', 'qris')->assertStatus(422)->assertJsonValidationErrors('payment_method');

        $this->assertSame(0, Participation::count());
        $this->assertSame(8, Patungan::find('gula-1')->collected_qty);
    }

    public function test_filling_the_last_quota_with_cod_marks_it_fulfilled(): void
    {
        Sanctum::actingAs($this->warga());

        $this->join('gula-1', 7, 'cod-fill-0001')->assertOk()->assertJsonPath('patungan.status', 'fulfilled');
    }

    public function test_quota_error_wins_over_cod_limit_and_rolls_back(): void
    {
        Sanctum::actingAs($this->warga());

        $this->join('gula-1', 10, 'cod-quota-001')->assertStatus(409)->assertJsonPath('error', 'quota_exceeded');
        $this->assertSame(0, Participation::count());
    }

    public function test_third_open_cod_is_422_and_rolls_back_the_quota(): void
    {
        Sanctum::actingAs($this->warga());

        $this->join('gula-1', 1, 'cod-limit-001')->assertOk();
        $this->join('gula-1', 1, 'cod-limit-002')->assertOk(); // tepat di batas 2
        $this->join('gula-1', 1, 'cod-limit-003') // di atas batas
            ->assertStatus(422)
            ->assertJsonPath('error', 'cod_limit_count')
            ->assertJsonPath('max_open', 2)
            ->assertJsonPath('open_count', 2);

        $this->assertSame(2, Participation::count());
        $this->assertSame(10, Patungan::find('gula-1')->collected_qty);
    }

    public function test_cod_total_exactly_at_the_limit_is_allowed_and_one_rupiah_over_is_not(): void
    {
        config(['naura.cod.max_open' => 10]);
        $this->bigPrices();

        Sanctum::actingAs($this->warga());
        $this->join('beras-1', 2, 'cod-amt-0001')->assertOk();                      // 200.000
        $this->join('beras-1', 1, 'cod-amt-0002')->assertOk();                      // 300.000 persis di batas
        $this->join('gula-1', 1, 'cod-amt-0003')                                    // + 15.500
            ->assertStatus(422)
            ->assertJsonPath('error', 'cod_limit_amount')
            ->assertJsonPath('open_total', 300000)
            ->assertJsonPath('max_total', 300000)
            ->assertJsonPath('needed', 15500);

        $over = $this->warga();
        Sanctum::actingAs($over);
        $this->join('beras-1', 2, 'cod-amt-0004')->assertOk();                      // 200.000
        $this->join('minyak-1', 1, 'cod-amt-0005')                                  // 200.000 + 100.001 = 300.001
            ->assertStatus(422)->assertJsonPath('error', 'cod_limit_amount');
        $this->assertSame(1, Participation::where('user_id', $over->id)->count());
    }

    public function test_a_single_cod_above_the_total_limit_is_rejected(): void
    {
        $this->bigPrices();
        Sanctum::actingAs($this->warga());

        $this->join('beras-1', 4, 'cod-big-00001')->assertStatus(422)->assertJsonPath('error', 'cod_limit_amount');
        $this->assertSame(0, Patungan::find('beras-1')->collected_qty);
    }

    public function test_limits_are_per_user_and_wallet_participations_do_not_count(): void
    {
        $a = $this->warga(500000);
        Sanctum::actingAs($a);
        $this->join('gula-1', 1, 'wallet-a-0001', 'wallet')->assertOk();
        $this->join('gula-1', 1, 'wallet-a-0002', 'wallet')->assertOk();
        $this->join('gula-1', 1, 'wallet-a-0003', 'wallet')->assertOk();
        $this->join('beras-1', 1, 'cod-a-000001')->assertOk(); // wallet tidak memakai jatah COD

        Sanctum::actingAs($this->warga());
        $this->join('beras-1', 1, 'cod-b-000001')->assertOk();
        $this->join('beras-1', 1, 'cod-b-000002')->assertOk();
    }

    public function test_blocked_user_cannot_use_cod_but_can_still_use_the_wallet_until_unblocked(): void
    {
        $user = $this->warga(100000);
        Sanctum::actingAs($user);

        $this->artisan('cod:block', ['phone' => $user->phone])->assertSuccessful();
        $this->assertNotNull($user->fresh()->cod_blocked_at);

        $this->join('gula-1', 1, 'cod-block-001')->assertStatus(422)->assertJsonPath('error', 'cod_blocked');
        $this->assertSame(0, Participation::count());
        $this->join('gula-1', 1, 'wallet-blk-01', 'wallet')->assertOk();

        $this->artisan('cod:unblock', ['phone' => $user->phone])->assertSuccessful();
        $this->assertNull($user->fresh()->cod_blocked_at);
        $this->join('gula-1', 1, 'cod-block-002')->assertOk();
    }

    public function test_block_command_takes_local_phone_formats_keeps_first_timestamp_and_rejects_strangers(): void
    {
        $user = $this->warga();
        $local = '0'.substr($user->phone, 3); // +628... -> 08...

        $this->artisan('cod:block', ['phone' => $local])->assertSuccessful();
        $first = $user->fresh()->cod_blocked_at;
        $this->travel(1)->hour();
        $this->artisan('cod:block', ['phone' => $local])->assertSuccessful();
        $this->assertSame($first, $user->fresh()->cod_blocked_at);

        $this->artisan('cod:block', ['phone' => '0899999999999'])->assertFailed();
        $this->artisan('cod:unblock', ['phone' => 'abc'])->assertFailed();
    }

    public function test_cod_is_refused_when_disabled_or_when_the_patungan_is_not_picked_up_at_posko(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);

        config(['naura.cod.enabled' => false]);
        $this->join('gula-1', 1, 'cod-off-00001')->assertStatus(422)->assertJsonPath('error', 'cod_unavailable');
        config(['naura.cod.enabled' => true]);

        $policy = app(CodPolicy::class);
        $patungan = Patungan::find('gula-1');
        $this->assertNull($policy->violation($user, $patungan, 1000));
        $patungan->setAttribute('fulfillment', 'rumah');
        $this->assertSame('cod_unavailable', $policy->violation($user, $patungan, 1000)['error']);
        $patungan->setAttribute('fulfillment', 'posko');
        $this->assertNull($policy->violation($user, $patungan, 1000));
    }

    public function test_expired_patungan_refunds_wallet_participants_only_and_cod_is_cancelled_without_credit(): void
    {
        $wallet = $this->warga(100000);
        $cod = $this->warga(0);
        Sanctum::actingAs($wallet);
        $this->join('gula-1', 2, 'exp-wallet-01', 'wallet')->assertOk();
        Sanctum::actingAs($cod);
        $this->join('gula-1', 3, 'exp-cod-00001')->assertOk();

        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();
        $this->artisan('patungan:close-expired')->assertSuccessful(); // diulang: tetap sekali

        $wallets = app(WalletService::class);
        $this->assertSame(100000, $wallets->balance($wallet));
        $this->assertSame(0, $wallets->balance($cod), 'COD tidak pernah meng-kredit dompet');
        $this->assertSame(1, WalletEntry::where('kind', 'refund')->count());
        $this->assertSame('refunded', Participation::where('user_id', $wallet->id)->value('status'));
        $this->assertSame('cancelled', Participation::where('user_id', $cod->id)->value('status'));
    }

    public function test_cancelled_cod_no_longer_counts_toward_the_limit(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);
        Patungan::whereKey('beras-1')->update(['closes_at' => now()->addDays(10)]);
        $this->join('gula-1', 1, 'free-cod-0001')->assertOk();
        $this->join('gula-1', 1, 'free-cod-0002')->assertOk();
        $this->join('beras-1', 1, 'free-cod-0003')->assertStatus(422)->assertJsonPath('error', 'cod_limit_count');

        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();

        $this->assertSame(0, app(CodPolicy::class)->usage($user)['open_count']);
        $this->assertSame(0, Participation::where('user_id', $user->id)->where('status', 'pending_cod')->count());
    }

    public function test_same_key_cod_replay_returns_the_same_result_and_does_not_count_twice(): void
    {
        config(['naura.cod.max_open' => 1]);
        Sanctum::actingAs($this->warga());

        $first = $this->join('gula-1', 2, 'cod-retry-0001')->assertOk();
        $second = $this->join('gula-1', 2, 'cod-retry-0001')->assertOk(); // di batas 1, tetap bukan 422

        $this->assertSame($first->json('participation'), $second->json('participation'));
        $this->assertSame(1, Participation::count());
        $this->assertSame(10, Patungan::find('gula-1')->collected_qty);
        $this->join('gula-1', 1, 'cod-retry-0002')->assertStatus(422)->assertJsonPath('error', 'cod_limit_count');
    }

    public function test_same_key_wallet_replay_debits_once_with_explicit_method(): void
    {
        $user = $this->warga(100000);
        Sanctum::actingAs($user);

        $this->join('gula-1', 2, 'wal-retry-0001', 'wallet')->assertOk();
        $this->join('gula-1', 2, 'wal-retry-0001', 'wallet')->assertOk();

        $this->assertSame(100000 - 31000, app(WalletService::class)->balance($user));
        $this->assertSame(1, Participation::count());
    }

    public function test_reusing_a_key_with_another_method_replays_the_first_and_never_charges(): void
    {
        $user = $this->warga(100000);
        Sanctum::actingAs($user);

        $this->join('gula-1', 2, 'mixed-key-001')->assertOk()->assertJsonPath('participation.payment_method', 'cod');
        $this->join('gula-1', 2, 'mixed-key-001', 'wallet')->assertOk()->assertJsonPath('participation.payment_method', 'cod');

        $this->assertSame(100000, app(WalletService::class)->balance($user));
        $this->assertSame(1, Participation::count());
    }

    public function test_my_participations_report_the_method(): void
    {
        Sanctum::actingAs($this->warga(100000));
        $this->join('gula-1', 1, 'list-cod-0001')->assertOk();
        $this->join('beras-1', 1, 'list-wal-0001', 'wallet')->assertOk();

        $list = $this->getJson('/api/v1/me/participations')->assertOk()->json();

        $this->assertSame(['wallet', 'cod'], array_column($list, 'payment_method'));
        $this->assertSame(['held', 'pending_cod'], array_column($list, 'status'));
    }

    public function test_cod_for_another_rt_or_unknown_patungan_is_404(): void
    {
        Patungan::whereKey('telur-1')->update(['rt_id' => $this->rtId('RT 04 / RW 03')]);
        Sanctum::actingAs($this->warga());

        $this->join('telur-1', 1, 'cod-404-00001')->assertNotFound();
        $this->join('xyz', 1, 'cod-404-00002')->assertNotFound();
    }

    public function test_legacy_rows_default_to_wallet(): void
    {
        $user = User::factory()->create(['rt_id' => $this->rtId()]);
        $id = DB::table('participations')->insertGetId([
            'patungan_id' => 'gula-1', 'user_id' => $user->id, 'qty' => 1, 'amount' => 15500,
            'status' => 'held', 'idempotency_key' => 'legacy-key-001', 'created_at' => now(), 'updated_at' => now(),
        ]);

        $this->assertSame('wallet', Participation::find($id)->payment_method->value);
    }
}
