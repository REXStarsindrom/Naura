<?php

namespace Tests\Feature;

use App\Enums\PaymentMethod;
use App\Models\DeliveryStop;
use App\Models\DriverEntry;
use App\Models\Participation;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesDeliveries;
use Tests\Concerns\MakesUsers;
use Tests\Concerns\UsesPrivateDisk;
use Tests\TestCase;

class DriverStopsTest extends TestCase
{
    use MakesDeliveries, MakesUsers, RefreshDatabase, UsesPrivateDisk;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        $this->usePrivateDisk();
        config(['delivery.fee_base' => 8000, 'delivery.fee_per_stop' => 2000, 'delivery.handover_max_attempts' => 5]);
    }

    private function act(User $user): void
    {
        Sanctum::actingAs($user->fresh());
    }

    /** Job rumah 2 titik, sudah diterima dan barangnya sudah diambil lewat API. */
    private function onTheRoad(int $residents = 2): array
    {
        [$delivery, $users] = $this->houseDelivery($residents);
        $driver = $this->driver();
        $this->act($driver);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")->assertOk();

        return [$delivery->fresh(), $driver, $users, $delivery->stops()->get()];
    }

    private function arrive(DeliveryStop $stop)
    {
        return $this->postJson("/api/v1/driver/stops/{$stop->id}/arrive");
    }

    private function handover(DeliveryStop $stop, array $body = [])
    {
        return $this->postJson("/api/v1/driver/stops/{$stop->id}/handover", $body);
    }

    // ---- arrive -------------------------------------------------------------------------------

    public function test_arrive_needs_pickup_first(): void
    {
        [$delivery] = $this->houseDelivery(1);
        $driver = $this->driver();
        $this->act($driver);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();

        $this->arrive($delivery->stops()->first())->assertStatus(422)
            ->assertJsonPath('error', 'invalid_transition')->assertJsonPath('from', 'accepted');
    }

    public function test_arrive_marks_the_stop_and_repeating_it_changes_nothing(): void
    {
        [, , , $stops] = $this->onTheRoad();

        $first = $this->arrive($stops[0])->assertOk()->assertJsonPath('stop.status', 'arrived')->assertJsonPath('delivery_status', 'picked_up')->json();
        $arrivedAt = $stops[0]->fresh()->arrived_at;
        $this->travel(5)->minutes();
        $this->arrive($stops[0])->assertOk()->assertJsonPath('stop.status', 'arrived');

        $this->assertTrue($arrivedAt->equalTo($stops[0]->fresh()->arrived_at));
        $this->assertSame('pending', $stops[1]->fresh()->status->value);
        $this->assertArrayNotHasKey('handover_code', $first['stop']);
    }

    public function test_other_drivers_and_other_roles_cannot_touch_a_stop(): void
    {
        [, , $users, $stops] = $this->onTheRoad();

        foreach ([$this->driver(), $users[0]] as $who) {
            $this->act($who);
            $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/arrive")->assertForbidden();
            $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/handover", ['code' => $stops[0]->handover_code])->assertForbidden();
            $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod")->assertForbidden();
        }
        $this->assertSame('pending', $stops[0]->fresh()->status->value);
    }

    public function test_the_driver_who_owns_another_job_cannot_touch_this_stop(): void
    {
        [, , , $stops] = $this->onTheRoad();
        [$otherDelivery] = $this->poskoDelivery('beras-1');
        $other = $this->driver();
        $this->act($other);
        $this->postJson("/api/v1/driver/jobs/{$otherDelivery->id}/accept")->assertOk();

        $this->arrive($stops[0])->assertForbidden();
    }

    // ---- handover: kode -----------------------------------------------------------------------

    public function test_handover_with_the_right_code_delivers_the_stop(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();

        $this->handover($stops[0], ['code' => $stops[0]->handover_code])
            ->assertOk()->assertJsonPath('stop.status', 'delivered')->assertJsonPath('stop.handover_method', 'code')
            ->assertJsonPath('delivery_status', 'picked_up');

        $fresh = $stops[0]->fresh();
        $this->assertNotNull($fresh->delivered_at);
        $this->assertSame('code', $fresh->handover_method);
    }

    public function test_a_wrong_code_is_rejected_and_the_stop_stays_arrived(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();
        $wrong = $stops[0]->handover_code === '0000' ? '1111' : '0000';

        $this->handover($stops[0], ['code' => $wrong])
            ->assertStatus(422)->assertExactJson(['error' => 'invalid_code', 'attempts_left' => 4]);

        $fresh = $stops[0]->fresh();
        $this->assertSame('arrived', $fresh->status->value);
        $this->assertNull($fresh->delivered_at);
        $this->assertSame(1, $fresh->code_attempts, 'percobaan salah tercatat meski responsnya galat');
    }

    public function test_the_code_for_another_residents_stop_does_not_work(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();
        // Dua titik bisa kebetulan sama kodenya; paksa beda supaya ujinya pasti.
        $stops[1]->update(['handover_code' => $stops[0]->handover_code === '1234' ? '4321' : '1234']);

        $this->handover($stops[0], ['code' => $stops[1]->fresh()->handover_code])->assertStatus(422)->assertJsonPath('error', 'invalid_code');
    }

    public function test_too_many_wrong_codes_lock_the_code_path_even_for_the_right_code(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();
        $wrong = $stops[0]->handover_code === '0000' ? '1111' : '0000';

        foreach ([4, 3, 2, 1, 0] as $left) {
            $this->handover($stops[0], ['code' => $wrong])->assertStatus(422)->assertJsonPath('attempts_left', $left);
        }

        $this->handover($stops[0], ['code' => $stops[0]->handover_code])->assertStatus(423)->assertExactJson(['error' => 'code_locked']);
        $this->assertSame('arrived', $stops[0]->fresh()->status->value);
        $this->assertTrue($this->postJson("/api/v1/driver/stops/{$stops[0]->id}/arrive")->json('stop.code_locked'));

        // Jalur foto tetap terbuka.
        $this->handover($stops[0], ['photo' => $this->photo()])->assertOk()->assertJsonPath('stop.handover_method', 'photo');
    }

    public function test_the_right_code_on_the_last_allowed_attempt_still_works(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();
        $wrong = $stops[0]->handover_code === '0000' ? '1111' : '0000';

        for ($i = 0; $i < 4; $i++) {
            $this->handover($stops[0], ['code' => $wrong])->assertStatus(422);
        }
        $this->handover($stops[0], ['code' => $stops[0]->handover_code])->assertOk();
    }

    // ---- handover: foto -----------------------------------------------------------------------

    public function test_handover_with_a_photo_stores_it_privately_with_time_and_coordinates(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();

        $this->handover($stops[0], ['photo' => $this->photo(), 'lat' => -6.9351, 'lng' => 107.6041])
            ->assertOk()->assertJsonPath('stop.status', 'delivered')->assertJsonPath('stop.handover_method', 'photo');

        $fresh = $stops[0]->fresh();
        Storage::disk('private')->assertExists($fresh->proof_photo);
        $this->assertStringStartsWith('delivery-proofs/', $fresh->proof_photo);
        $this->assertEqualsWithDelta(-6.9351, $fresh->proof_lat, 0.00001);
        $this->assertNotNull($fresh->delivered_at);
    }

    public function test_a_wrong_code_with_a_photo_is_still_rejected_and_stores_nothing(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();
        $wrong = $stops[0]->handover_code === '0000' ? '1111' : '0000';

        $this->handover($stops[0], ['code' => $wrong, 'photo' => $this->photo()])->assertStatus(422)->assertJsonPath('error', 'invalid_code');

        $this->assertSame('arrived', $stops[0]->fresh()->status->value);
        $this->assertSame([], Storage::disk('private')->allFiles('delivery-proofs'));
    }

    public function test_handover_needs_a_code_or_a_photo_and_valid_input(): void
    {
        [, , , $stops] = $this->onTheRoad();
        $this->arrive($stops[0])->assertOk();

        $this->handover($stops[0], [])->assertStatus(422);
        $this->handover($stops[0], ['code' => '12'])->assertStatus(422);
        $this->handover($stops[0], ['code' => 'abcd'])->assertStatus(422);
        $this->handover($stops[0], ['photo' => \Illuminate\Http\UploadedFile::fake()->create('x.pdf', 10, 'application/pdf')])->assertStatus(422);
        $this->handover($stops[0], ['photo' => $this->photo(), 'lat' => 90, 'lng' => 107.6])->assertStatus(422);
        $this->assertSame('arrived', $stops[0]->fresh()->status->value);
    }

    public function test_handover_before_arriving_is_422_and_repeating_a_handover_is_harmless(): void
    {
        [, , , $stops] = $this->onTheRoad();

        $this->handover($stops[0], ['code' => $stops[0]->handover_code])
            ->assertStatus(422)->assertJsonPath('error', 'invalid_transition')->assertJsonPath('from', 'pending');

        $this->arrive($stops[0])->assertOk();
        $this->handover($stops[0], ['code' => $stops[0]->handover_code])->assertOk();
        $this->handover($stops[0], ['code' => $stops[0]->handover_code])->assertOk()->assertJsonPath('stop.status', 'delivered');
    }

    // ---- selesai ------------------------------------------------------------------------------

    public function test_job_completes_after_the_last_handover_and_pays_the_fee_once(): void
    {
        [$delivery, $driver, , $stops] = $this->onTheRoad();

        foreach ($stops as $i => $stop) {
            $this->arrive($stop)->assertOk();
            $this->handover($stop, ['code' => $stop->handover_code])
                ->assertOk()->assertJsonPath('delivery_status', $i === 1 ? 'completed' : 'picked_up');
        }

        $fresh = $delivery->fresh();
        $this->assertSame('completed', $fresh->status->value);
        $this->assertNotNull($fresh->completed_at);
        $this->assertSame([12000], DriverEntry::where('driver_id', $driver->id)->where('kind', 'job_fee')->pluck('amount')->all());

        $this->handover($stops[1], ['code' => $stops[1]->handover_code])->assertOk(); // ulangan tidak membayar lagi
        $this->assertSame(1, DriverEntry::where('kind', 'job_fee')->count());
    }

    // ---- COD ----------------------------------------------------------------------------------

    private function codJob(): array
    {
        $patungan = $this->fulfilled();
        $codUser = $this->wargaWithAddress();
        $walletUser = $this->wargaWithAddress(-6.94, 107.61);
        $this->participate($patungan, $codUser, 2, PaymentMethod::Cod);
        $this->participate($patungan, $walletUser, 1);
        $delivery = app(\App\Actions\CreateDelivery::class)($patungan, \App\Enums\Fulfillment::Rumah);
        $driver = $this->driver();
        $this->act($driver);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")->assertOk();
        $stops = $delivery->stops()->get();

        return [$delivery->fresh(), $driver, $stops, 2 * $patungan->group_price];
    }

    public function test_cod_records_the_cash_once_and_adds_to_cash_owed(): void
    {
        [, $driver, $stops, $amount] = $this->codJob();
        $this->assertSame($amount, $stops[0]->cod_amount);

        $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod")->assertStatus(422)->assertJsonPath('error', 'invalid_transition'); // belum sampai

        $this->arrive($stops[0])->assertOk();
        $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod", ['amount' => $amount])
            ->assertOk()->assertJsonPath('stop.cod_collected', true);
        $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod")->assertOk(); // ulangan jaringan

        $this->assertSame([$amount], DriverEntry::where('driver_id', $driver->id)->where('kind', 'cod_collected')->pluck('amount')->all());
        $this->assertSame($amount, DriverEntry::cashOwed($driver->id));
    }

    public function test_cod_rejects_a_wrong_amount_and_stops_without_cod(): void
    {
        [, $driver, $stops, $amount] = $this->codJob();
        $this->arrive($stops[0])->assertOk();
        $this->arrive($stops[1])->assertOk();

        $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod", ['amount' => $amount - 1])
            ->assertStatus(422)->assertExactJson(['error' => 'amount_mismatch', 'expected' => $amount]);
        $this->postJson("/api/v1/driver/stops/{$stops[1]->id}/cod")->assertStatus(422)->assertJsonPath('error', 'no_cod');

        $this->assertSame(0, DriverEntry::cashOwed($driver->id));
        $this->assertNull($stops[0]->fresh()->cod_collected_at);
    }

    public function test_a_cod_job_is_not_complete_until_the_cash_is_recorded(): void
    {
        [$delivery, $driver, $stops, $amount] = $this->codJob();

        foreach ($stops as $stop) {
            $this->arrive($stop)->assertOk();
            $this->handover($stop, ['code' => $stop->handover_code])->assertOk();
        }
        $this->assertSame('picked_up', $delivery->fresh()->status->value, 'semua serah terima selesai tapi tunai belum dicatat');
        $this->assertSame(0, DriverEntry::where('kind', 'job_fee')->count());

        $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod")->assertOk()->assertJsonPath('delivery_status', 'completed');
        $this->assertSame('completed', $delivery->fresh()->status->value);
        $this->assertSame(1, DriverEntry::where('kind', 'job_fee')->count());
        $this->assertSame($amount, DriverEntry::cashOwed($driver->id));
    }

    public function test_cod_collected_before_handover_also_completes_once_handed_over(): void
    {
        [$delivery, , $stops] = $this->codJob();

        $this->arrive($stops[0])->assertOk();
        $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod")->assertOk()->assertJsonPath('delivery_status', 'picked_up');
        $this->handover($stops[0], ['code' => $stops[0]->handover_code])->assertOk();
        $this->arrive($stops[1])->assertOk();
        $this->handover($stops[1], ['code' => $stops[1]->handover_code])->assertOk()->assertJsonPath('delivery_status', 'completed');
        $this->assertSame('completed', $delivery->fresh()->status->value);
    }

    public function test_cod_participation_status_is_untouched_by_the_delivery_flow(): void
    {
        [, , $stops] = $this->codJob();
        $this->arrive($stops[0])->assertOk();
        $this->postJson("/api/v1/driver/stops/{$stops[0]->id}/cod")->assertOk();

        $this->assertSame(1, Participation::where('status', Participation::PENDING_COD)->count(), 'pelepasan dana adalah tugas 5.4, bukan irisan ini');
    }
}
