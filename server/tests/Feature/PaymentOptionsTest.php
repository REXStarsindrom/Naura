<?php

namespace Tests\Feature;

use App\Models\Patungan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class PaymentOptionsTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    private function optionsFor(string $id, string $query = ''): TestResponse
    {
        return $this->getJson("/api/v1/patungan/{$id}/payment-options{$query}");
    }

    private function join(string $id, int $qty, string $key, string $method): TestResponse
    {
        return $this->postJson("/api/v1/patungan/{$id}/join", ['qty' => $qty, 'payment_method' => $method], ['Idempotency-Key' => $key]);
    }

    /** @return array<string, array{available: bool, reason: ?string}> */
    private function byMethod(TestResponse $r): array
    {
        return collect($r->json('methods'))->keyBy('method')->all();
    }

    public function test_both_methods_available_with_amount_balance_and_cod_limits(): void
    {
        Sanctum::actingAs($this->warga(100000));

        $r = $this->optionsFor('gula-1', '?qty=2')->assertOk()
            ->assertJsonPath('amount', 31000)->assertJsonPath('balance', 100000)->assertJsonPath('qty', 2)
            ->assertJsonPath('cod', ['max_open' => 2, 'max_total' => 300000, 'open_count' => 0, 'open_total' => 0]);

        $m = $this->byMethod($r);
        $this->assertTrue($m['wallet']['available']);
        $this->assertNull($m['wallet']['reason']);
        $this->assertTrue($m['cod']['available']);
        $this->assertNull($m['cod']['reason']);
    }

    public function test_qty_defaults_to_one_and_is_validated(): void
    {
        Sanctum::actingAs($this->warga(100000));

        $this->optionsFor('gula-1')->assertOk()->assertJsonPath('amount', 15500)->assertJsonPath('qty', 1);
        $this->optionsFor('gula-1', '?qty=0')->assertStatus(422);
        $this->optionsFor('gula-1', '?qty=abc')->assertStatus(422);
    }

    public function test_short_balance_disables_only_the_wallet(): void
    {
        Sanctum::actingAs($this->warga(10000));

        $m = $this->byMethod($this->optionsFor('gula-1', '?qty=2')->assertOk());

        $this->assertFalse($m['wallet']['available']);
        $this->assertSame('insufficient_balance', $m['wallet']['reason']);
        $this->assertTrue($m['cod']['available']);
    }

    public function test_exactly_enough_balance_is_available(): void
    {
        Sanctum::actingAs($this->warga(31000));

        $this->assertTrue($this->byMethod($this->optionsFor('gula-1', '?qty=2'))['wallet']['available']);
    }

    public function test_cod_reasons_for_limit_blocked_and_disabled(): void
    {
        $user = $this->warga(100000);
        Sanctum::actingAs($user);
        $this->join('gula-1', 1, 'opt-cod-00001', 'cod')->assertOk();
        $this->join('gula-1', 1, 'opt-cod-00002', 'cod')->assertOk();

        $r = $this->optionsFor('gula-1')->assertOk()->assertJsonPath('cod.open_count', 2)->assertJsonPath('cod.open_total', 31000);
        $this->assertSame('cod_limit_count', $this->byMethod($r)['cod']['reason']);
        $this->assertTrue($this->byMethod($r)['wallet']['available'], 'wallet tetap tersedia');

        config(['naura.cod.max_open' => 5, 'naura.cod.max_total' => 40000]);
        $this->assertSame('cod_limit_amount', $this->byMethod($this->optionsFor('gula-1', '?qty=1'))['cod']['reason']);

        config(['naura.cod.max_total' => 300000]);
        $this->artisan('cod:block', ['phone' => $user->phone])->assertSuccessful();
        Sanctum::actingAs($user->fresh()); // request nyata selalu memuat user baru dari DB
        $this->assertSame('cod_blocked', $this->byMethod($this->optionsFor('gula-1'))['cod']['reason']);

        config(['naura.cod.enabled' => false]);
        $this->assertSame('cod_unavailable', $this->byMethod($this->optionsFor('gula-1'))['cod']['reason']);
    }

    public function test_options_and_join_agree_on_cod(): void
    {
        Sanctum::actingAs($this->warga());
        $this->join('gula-1', 1, 'agree-00001', 'cod')->assertOk();
        $this->join('gula-1', 1, 'agree-00002', 'cod')->assertOk();

        $reason = $this->byMethod($this->optionsFor('gula-1'))['cod']['reason'];
        $this->join('gula-1', 1, 'agree-00003', 'cod')->assertStatus(422)->assertJsonPath('error', $reason);
    }

    public function test_other_rt_unknown_id_and_anonymous(): void
    {
        $this->optionsFor('gula-1')->assertUnauthorized();

        Patungan::whereKey('telur-1')->update(['rt_id' => $this->rtId('RT 04 / RW 03')]);
        Sanctum::actingAs($this->warga());
        $this->optionsFor('telur-1')->assertNotFound();
        $this->optionsFor('xyz')->assertNotFound();
    }
}
