<?php

namespace Tests\Feature;

use App\Models\Patungan;
use App\Models\User;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class DemoBatchTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    public function test_open_adds_a_fresh_batch_and_leaves_the_seeded_one_alone(): void
    {
        $this->artisan('demo:batch open beras --quota=6 --days=3')->assertSuccessful();

        $new = Patungan::findOrFail('beras-2');
        $this->assertSame(0, $new->collected_qty);
        $this->assertSame(6, $new->target_qty);
        $this->assertSame('open', $new->status->value);
        $this->assertTrue($new->closes_at->isFuture());
        $this->assertSame(13000, $new->group_price);
        $this->assertSame(15, Patungan::find('beras-1')->collected_qty);

        $this->artisan('demo:batch open beras')->assertSuccessful();
        $this->assertTrue(Patungan::whereKey('beras-3')->exists());
    }

    public function test_fill_buys_the_rest_through_the_real_join_path(): void
    {
        $this->artisan('demo:batch open gula --quota=4')->assertSuccessful();
        $this->artisan('demo:batch fill gula-2')->assertSuccessful();

        $this->assertSame('fulfilled', Patungan::find('gula-2')->status->value);
        $this->assertSame(4, Patungan::find('gula-2')->collected_qty);

        $neighbour = User::where('phone', '+6280000000000')->firstOrFail();
        $this->assertSame(0, app(WalletService::class)->balance($neighbour));
        $this->assertSame(['topup_simulated', 'join'], $neighbour->wallet->entries()->orderBy('id')->pluck('kind')->all());

        $this->artisan('demo:batch fill gula-2')->assertFailed();
    }

    public function test_close_runs_the_real_closer_and_refunds(): void
    {
        $this->artisan('demo:batch open minyak --quota=10')->assertSuccessful();

        $ibu = $this->warga(50000);
        Sanctum::actingAs($ibu);
        $this->postJson('/api/v1/patungan/minyak-2/join', ['qty' => 2], ['Idempotency-Key' => 'demo-test-0001'])->assertOk();
        $this->assertSame(18000, app(WalletService::class)->balance($ibu));

        $this->artisan('demo:batch close minyak-2')->assertSuccessful();

        $this->assertSame('cancelled', Patungan::find('minyak-2')->status->value);
        $this->assertSame(50000, app(WalletService::class)->balance($ibu));
        $this->artisan('demo:batch close minyak-2')->assertFailed();
    }

    public function test_unknown_product_or_action_is_refused(): void
    {
        $this->artisan('demo:batch open durian')->assertFailed();
        $this->artisan('demo:batch hapus beras-1')->assertFailed();
    }

    public function test_refuses_to_run_outside_local_and_testing(): void
    {
        $this->app->detectEnvironment(fn () => 'production');

        $this->artisan('demo:batch open beras')->assertFailed();
        $this->assertFalse(Patungan::whereKey('beras-2')->exists());
    }
}
