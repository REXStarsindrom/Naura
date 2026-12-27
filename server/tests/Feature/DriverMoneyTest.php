<?php

namespace Tests\Feature;

use App\Enums\Fulfillment;
use App\Enums\PaymentMethod;
use App\Models\DriverEntry;
use App\Models\Remittance;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesDeliveries;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class DriverMoneyTest extends TestCase
{
    use MakesDeliveries, MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        config(['delivery.fee_base' => 8000, 'delivery.fee_per_stop' => 2000]);
    }

    private function act(User $user): void
    {
        Sanctum::actingAs($user->fresh());
    }

    /** Job posko dengan COD sebesar $qty * harga, diantar sampai selesai oleh $driver lewat API. */
    private function finishCodJob(User $driver, string $patunganId, int $qty): int
    {
        $patungan = $this->fulfilled($patunganId);
        $this->participate($patungan, $this->warga(), $qty, PaymentMethod::Cod);
        $delivery = app(\App\Actions\CreateDelivery::class)($patungan, Fulfillment::Posko);
        $stop = $delivery->stops()->sole();

        $this->act($driver);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")->assertOk();
        $this->postJson("/api/v1/driver/stops/{$stop->id}/arrive")->assertOk();
        $this->postJson("/api/v1/driver/stops/{$stop->id}/handover", ['code' => $stop->handover_code])->assertOk();
        $this->postJson("/api/v1/driver/stops/{$stop->id}/cod")->assertOk()->assertJsonPath('delivery_status', 'completed');

        return $qty * $patungan->group_price;
    }

    public function test_a_new_driver_has_nothing(): void
    {
        $this->act($this->driver());

        $this->getJson('/api/v1/driver/earnings')->assertOk()->assertExactJson([
            'earnings_total' => 0, 'earnings_today' => 0, 'jobs_completed' => 0,
            'cash_owed' => 0, 'cash_pending_remittance' => 0, 'cash_remittable' => 0, 'entries' => [],
        ]);
        $this->getJson('/api/v1/driver/remittances')->assertOk()->assertExactJson([]);
    }

    public function test_a_finished_job_pays_the_fee_and_leaves_the_cash_owed(): void
    {
        $driver = $this->driver();
        $cash = $this->finishCodJob($driver, 'gula-1', 3);

        $json = $this->getJson('/api/v1/driver/earnings')->assertOk()->json();

        $this->assertSame(10000, $json['earnings_total']);
        $this->assertSame(10000, $json['earnings_today']);
        $this->assertSame(1, $json['jobs_completed']);
        $this->assertSame($cash, $json['cash_owed']);
        $this->assertSame($cash, $json['cash_remittable']);
        $this->assertSame(['cod_collected', 'job_fee'], array_column($json['entries'], 'kind') === ['job_fee', 'cod_collected'] ? ['cod_collected', 'job_fee'] : array_column($json['entries'], 'kind'));
        $this->assertArrayNotHasKey('driver_id', $json['entries'][0]);
    }

    public function test_earnings_today_only_counts_today(): void
    {
        $driver = $this->driver();
        $this->finishCodJob($driver, 'gula-1', 1);
        $this->travel(2)->days();
        $this->finishCodJob($driver, 'beras-1', 1);

        $json = $this->getJson('/api/v1/driver/earnings')->json();
        $this->assertSame(20000, $json['earnings_total']);
        $this->assertSame(10000, $json['earnings_today']);
    }

    public function test_drivers_only_see_their_own_money(): void
    {
        $a = $this->driver();
        $b = $this->driver();
        $this->finishCodJob($a, 'gula-1', 1);

        $this->act($b);
        $this->getJson('/api/v1/driver/earnings')->assertJsonPath('earnings_total', 0)->assertJsonPath('cash_owed', 0);
    }

    // ---- setoran ------------------------------------------------------------------------------

    public function test_a_confirmed_remittance_zeroes_the_cash_owed(): void
    {
        $driver = $this->driver();
        $cash = $this->finishCodJob($driver, 'gula-1', 3);

        $created = $this->postJson('/api/v1/driver/remittances')->assertCreated()->assertJsonPath('status', 'pending')->assertJsonPath('amount', $cash)->json();
        $this->assertArrayNotHasKey('driver_id', $created);

        // Diajukan belum berarti terkonfirmasi: tunai terutang belum turun, tetapi tidak bisa diajukan dua kali.
        $json = $this->getJson('/api/v1/driver/earnings')->json();
        $this->assertSame($cash, $json['cash_owed']);
        $this->assertSame($cash, $json['cash_pending_remittance']);
        $this->assertSame(0, $json['cash_remittable']);

        $this->artisan('remittance:confirm', ['id' => $created['id']])->assertSuccessful();

        $json = $this->getJson('/api/v1/driver/earnings')->json();
        $this->assertSame(0, $json['cash_owed']);
        $this->assertSame(0, $json['cash_pending_remittance']);
        $this->assertSame(0, DriverEntry::cashOwed($driver->id));
        $this->assertSame(10000, $json['earnings_total'], 'upah tidak ikut berkurang');

        $remittance = Remittance::findOrFail($created['id']);
        $this->assertSame('confirmed', $remittance->status);
        $this->assertNotNull($remittance->confirmed_at);
        $this->assertSame([-$cash], DriverEntry::where('kind', 'remittance')->pluck('amount')->all());
    }

    public function test_confirming_twice_does_not_deduct_twice(): void
    {
        $driver = $this->driver();
        $this->finishCodJob($driver, 'gula-1', 3);
        $this->finishCodJob($driver, 'beras-1', 2); // saldo lain supaya pengurangan ganda terlihat
        $first = $this->postJson('/api/v1/driver/remittances', ['amount' => 10000])->assertCreated()->json('id');

        $this->artisan('remittance:confirm', ['id' => $first])->assertSuccessful();
        $owedAfterOnce = DriverEntry::cashOwed($driver->id);
        $this->artisan('remittance:confirm', ['id' => $first])->assertSuccessful();

        $this->assertSame($owedAfterOnce, DriverEntry::cashOwed($driver->id));
        $this->assertSame(1, DriverEntry::where('kind', 'remittance')->count());
    }

    public function test_partial_remittances_and_the_limit_of_what_is_owed(): void
    {
        $driver = $this->driver();
        $cash = $this->finishCodJob($driver, 'gula-1', 4); // 62000

        $this->postJson('/api/v1/driver/remittances', ['amount' => 20000])->assertCreated();
        $this->getJson('/api/v1/driver/earnings')->assertJsonPath('cash_remittable', $cash - 20000);

        $this->postJson('/api/v1/driver/remittances', ['amount' => $cash - 20000 + 1])
            ->assertStatus(422)->assertExactJson(['error' => 'amount_exceeds_owed', 'remittable' => $cash - 20000]);
        $this->postJson('/api/v1/driver/remittances')->assertCreated()->assertJsonPath('amount', $cash - 20000);
        $this->postJson('/api/v1/driver/remittances')->assertStatus(422)->assertJsonPath('error', 'nothing_to_remit');

        $this->assertSame(2, Remittance::count());
        $this->assertSame($cash, DriverEntry::cashOwed($driver->id), 'belum ada yang dikonfirmasi');
    }

    public function test_remittance_without_cash_or_with_bad_amounts_is_refused(): void
    {
        $driver = $this->driver();
        $this->act($driver);
        $this->postJson('/api/v1/driver/remittances')->assertStatus(422)->assertJsonPath('error', 'nothing_to_remit');

        $this->finishCodJob($driver, 'gula-1', 1);
        foreach ([0, -5, 'abc', 1.5] as $bad) {
            $this->postJson('/api/v1/driver/remittances', ['amount' => $bad])->assertStatus(422);
        }
        $this->assertSame(0, Remittance::count());
    }

    public function test_confirm_command_handles_unknown_ids(): void
    {
        $this->artisan('remittance:confirm', ['id' => 999])->assertFailed();
    }

    public function test_the_remittance_list_is_per_driver(): void
    {
        $a = $this->driver();
        $b = $this->driver();
        $this->finishCodJob($a, 'gula-1', 1);
        $this->postJson('/api/v1/driver/remittances')->assertCreated();

        $this->assertCount(1, $this->getJson('/api/v1/driver/remittances')->json());
        $this->act($b);
        $this->assertCount(0, $this->getJson('/api/v1/driver/remittances')->json());
    }

    // ---- ledger -------------------------------------------------------------------------------

    public function test_ledger_rows_are_never_updated_or_deleted(): void
    {
        $driver = $this->driver();
        $delivery = app(\App\Actions\CreateDelivery::class)($this->fulfilled());
        $entry = DriverEntry::record($driver->id, DriverEntry::JOB_FEE, 10000, $delivery);

        $this->assertThrows(fn () => $entry->update(['amount' => 1]), \LogicException::class);
        $this->assertThrows(fn () => $entry->delete(), \LogicException::class);
        $this->assertSame(10000, $entry->fresh()->amount);
    }

    public function test_recording_the_same_event_twice_keeps_one_row(): void
    {
        $driver = $this->driver();
        $delivery = app(\App\Actions\CreateDelivery::class)($this->fulfilled());

        DriverEntry::record($driver->id, DriverEntry::JOB_FEE, 10000, $delivery);
        DriverEntry::record($driver->id, DriverEntry::JOB_FEE, 99999, $delivery);

        $this->assertSame([10000], DriverEntry::pluck('amount')->all());
    }
}
