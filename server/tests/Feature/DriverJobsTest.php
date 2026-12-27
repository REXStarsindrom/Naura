<?php

namespace Tests\Feature;

use App\Models\Delivery;
use App\Models\DriverProfile;
use App\Models\LocationPing;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesDeliveries;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class DriverJobsTest extends TestCase
{
    use MakesDeliveries, MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    private function act($user): void
    {
        Sanctum::actingAs($user->fresh());
    }

    // ---- online / offline / location ----------------------------------------------------------

    public function test_driver_toggles_online_and_offline(): void
    {
        $driver = $this->driver(online: false);
        $this->act($driver);

        $this->postJson('/api/v1/driver/online')->assertOk()->assertJsonPath('is_online', true);
        $this->assertTrue($driver->driverProfile()->first()->is_online);
        $this->getJson('/api/v1/driver/profile')->assertOk()->assertJsonPath('is_online', true)->assertJsonPath('plate', 'D 1234 ABC');
        $this->postJson('/api/v1/driver/offline')->assertOk()->assertJsonPath('is_online', false);
    }

    public function test_going_offline_is_refused_while_a_job_is_active(): void
    {
        [$delivery] = $this->poskoDelivery();
        $driver = $this->driver();
        $this->act($driver);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();

        $this->postJson('/api/v1/driver/offline')->assertStatus(409)->assertJsonPath('error', 'has_active_job');
        $this->assertTrue($driver->driverProfile()->first()->is_online);
    }

    public function test_location_ping_is_stored_and_moves_the_last_position(): void
    {
        $driver = $this->driver();
        $this->act($driver);

        $this->postJson('/api/v1/driver/location', ['lat' => -6.9339, 'lng' => 107.6047, 'speed' => 7.5, 'heading' => 90])
            ->assertOk()->assertExactJson(['ok' => true]);

        $profile = DriverProfile::where('user_id', $driver->id)->firstOrFail();
        $this->assertEqualsWithDelta(-6.9339, $profile->last_lat, 0.00001);
        $this->assertNotNull($profile->last_seen_at);
        $ping = LocationPing::sole();
        $this->assertSame($driver->id, $ping->driver_id);
        $this->assertNull($ping->delivery_id);
        $this->assertEqualsWithDelta(7.5, $ping->speed, 0.001);
    }

    public function test_ping_during_a_job_is_tagged_with_the_delivery(): void
    {
        [$delivery] = $this->poskoDelivery();
        $driver = $this->driver();
        $this->act($driver);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();

        $this->postJson('/api/v1/driver/location', ['lat' => -6.93, 'lng' => 107.6])->assertOk();

        $this->assertSame($delivery->id, LocationPing::sole()->delivery_id);
    }

    public function test_location_is_refused_while_offline(): void
    {
        $this->act($this->driver(online: false));

        $this->postJson('/api/v1/driver/location', ['lat' => -6.93, 'lng' => 107.6])->assertStatus(409)->assertJsonPath('error', 'not_online');
        $this->assertSame(0, LocationPing::count());
    }

    public function test_location_validates_the_payload(): void
    {
        $this->act($this->driver());

        $bad = [
            ['lat' => -12, 'lng' => 107.6], ['lat' => 7, 'lng' => 107.6], ['lat' => -6.9, 'lng' => 94],
            ['lat' => -6.9, 'lng' => 142], ['lat' => 'x', 'lng' => 107.6], ['lat' => -6.9],
            ['lat' => -6.9, 'lng' => 107.6, 'speed' => -1], ['lat' => -6.9, 'lng' => 107.6, 'speed' => 500],
            ['lat' => -6.9, 'lng' => 107.6, 'heading' => 361],
            ['lat' => -6.9, 'lng' => 107.6, 'recorded_at' => now()->addHour()->toIso8601String()],
            ['lat' => -6.9, 'lng' => 107.6, 'recorded_at' => now()->subDays(2)->toIso8601String()],
            ['lat' => -6.9, 'lng' => 107.6, 'recorded_at' => 'kemarin sore'],
        ];
        foreach ($bad as $payload) {
            $this->postJson('/api/v1/driver/location', $payload)->assertStatus(422);
        }
        $this->assertSame(0, LocationPing::count());
    }

    public function test_a_late_queued_ping_is_stored_but_does_not_move_the_last_position_backwards(): void
    {
        $driver = $this->driver();
        $this->act($driver);
        $this->postJson('/api/v1/driver/location', ['lat' => -6.90, 'lng' => 107.60, 'recorded_at' => now()->toIso8601String()])->assertOk();
        $this->postJson('/api/v1/driver/location', ['lat' => -6.80, 'lng' => 107.50, 'recorded_at' => now()->subMinutes(5)->toIso8601String()])->assertOk();

        $this->assertSame(2, LocationPing::count());
        $profile = DriverProfile::where('user_id', $driver->id)->firstOrFail();
        $this->assertEqualsWithDelta(-6.90, $profile->last_lat, 0.00001);
    }

    public function test_location_is_throttled(): void
    {
        $this->act($this->driver());

        for ($i = 0; $i < 30; $i++) {
            $this->postJson('/api/v1/driver/location', ['lat' => -6.93, 'lng' => 107.6])->assertOk();
        }
        $this->postJson('/api/v1/driver/location', ['lat' => -6.93, 'lng' => 107.6])->assertStatus(429);
        $this->assertSame(30, LocationPing::count());
    }

    // ---- papan job ----------------------------------------------------------------------------

    public function test_board_lists_pending_jobs_without_any_handover_code_and_with_distance(): void
    {
        [$delivery] = $this->houseDelivery(2);
        $driver = $this->driver();
        $driver->driverProfile->forceFill(['last_lat' => -6.9350, 'last_lng' => 107.6040])->save();
        $this->act($driver);

        $response = $this->getJson('/api/v1/driver/jobs')->assertOk();
        $row = $response->json(0);

        $this->assertSame($delivery->id, $row['id']);
        $this->assertSame('pending', $row['status']);
        $this->assertSame('rumah', $row['fulfillment']);
        $this->assertSame(2, $row['stops_count']);
        $this->assertSame((int) config('delivery.fee_base') + 2 * (int) config('delivery.fee_per_stop'), $row['fee']);
        $this->assertSame(0, $row['distance_m'], 'titik pertama tepat di posisi driver');
        $this->assertSame('Gula Pasir', $row['patungan']['name']);
        foreach ($delivery->stops as $stop) {
            $this->assertStringNotContainsString('"'.$stop->handover_code.'"', $response->getContent());
        }
        $this->assertStringNotContainsString('handover_code', $response->getContent());
    }

    public function test_board_hides_taken_and_rejected_jobs(): void
    {
        [$a] = $this->poskoDelivery('gula-1');
        [$b] = $this->poskoDelivery('beras-1');
        [$c] = $this->poskoDelivery('telur-1');
        $me = $this->driver();
        $other = $this->driver();

        $this->act($other);
        $this->postJson("/api/v1/driver/jobs/{$a->id}/accept")->assertOk();

        $this->act($me);
        $this->postJson("/api/v1/driver/jobs/{$b->id}/reject")->assertOk();

        $this->assertSame([$c->id], array_column($this->getJson('/api/v1/driver/jobs')->assertOk()->json(), 'id'));

        $this->act($other);
        $this->assertSame([$b->id, $c->id], array_column($this->getJson('/api/v1/driver/jobs')->json(), 'id'), 'penolakan hanya berlaku untuk driver yang menolak');
    }

    public function test_job_detail_hides_residents_from_drivers_who_have_not_accepted_it(): void
    {
        [$delivery] = $this->houseDelivery(2);
        $me = $this->driver();
        $this->act($me);

        $preview = $this->getJson("/api/v1/driver/jobs/{$delivery->id}")->assertOk()->json();
        $this->assertArrayNotHasKey('recipient_name', $preview['stops'][0]);
        $this->assertArrayNotHasKey('address', $preview['stops'][0]);
        $this->assertSame(-6.935, $preview['stops'][0]['lat'], 'koordinat dikaburkan ke 3 desimal');

        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
        $own = $this->getJson("/api/v1/driver/jobs/{$delivery->id}")->assertOk()->json();
        $this->assertSame('Rumah 1', $own['stops'][0]['address']);
        $this->assertNotNull($own['stops'][0]['recipient_name']);
        $this->assertArrayNotHasKey('handover_code', $own['stops'][0]);

        $this->act($this->driver());
        $this->getJson("/api/v1/driver/jobs/{$delivery->id}")->assertForbidden();
        $this->getJson('/api/v1/driver/jobs/9999')->assertNotFound();
    }

    public function test_mine_lists_only_my_jobs(): void
    {
        [$a] = $this->poskoDelivery('gula-1');
        [$b] = $this->poskoDelivery('beras-1');
        $me = $this->driver();
        $other = $this->driver();

        $this->act($other);
        $this->postJson("/api/v1/driver/jobs/{$b->id}/accept")->assertOk();
        $this->act($me);
        $this->postJson("/api/v1/driver/jobs/{$a->id}/accept")->assertOk();

        $this->assertSame([$a->id], array_column($this->getJson('/api/v1/driver/jobs/mine')->assertOk()->json(), 'id'));
    }

    // ---- accept atomik ------------------------------------------------------------------------

    public function test_two_drivers_accepting_the_same_job_one_wins_200_and_one_gets_409(): void
    {
        [$delivery] = $this->poskoDelivery();
        $first = $this->driver();
        $second = $this->driver();

        $this->act($first);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")
            ->assertOk()->assertJsonPath('status', 'accepted')->assertJsonPath('id', $delivery->id);

        $this->act($second);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertStatus(409)->assertExactJson(['error' => 'job_taken']);

        $fresh = $delivery->fresh();
        $this->assertSame($first->id, $fresh->driver_id);
        $this->assertSame('accepted', $fresh->status->value);
        $this->assertNotNull($fresh->assigned_at);
    }

    public function test_accepting_again_by_the_winner_is_not_a_second_win(): void
    {
        [$delivery] = $this->poskoDelivery();
        $this->act($this->driver());

        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertStatus(409);
    }

    public function test_accept_needs_online_and_no_other_active_job_and_an_existing_job(): void
    {
        [$a] = $this->poskoDelivery('gula-1');
        [$b] = $this->poskoDelivery('beras-1');

        $this->act($this->driver(online: false));
        $this->postJson("/api/v1/driver/jobs/{$a->id}/accept")->assertStatus(409)->assertJsonPath('error', 'not_online');

        $busy = $this->driver();
        $this->act($busy);
        $this->postJson("/api/v1/driver/jobs/{$a->id}/accept")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$b->id}/accept")->assertStatus(409)->assertJsonPath('error', 'already_has_active_job');
        $this->assertNull($b->fresh()->driver_id);

        $this->act($this->driver());
        $this->postJson('/api/v1/driver/jobs/9999/accept')->assertNotFound();
    }

    public function test_a_cancelled_job_cannot_be_accepted(): void
    {
        [$delivery] = $this->poskoDelivery();
        $delivery->update(['status' => 'cancelled']);
        $this->act($this->driver());

        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertStatus(409)->assertJsonPath('error', 'job_unavailable');
    }

    // ---- tolak --------------------------------------------------------------------------------

    public function test_reject_on_the_board_records_it_and_changes_nothing_on_the_job(): void
    {
        [$delivery] = $this->poskoDelivery();
        $this->act($this->driver());

        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/reject")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/reject")->assertOk(); // diulang tidak apa-apa

        $this->assertSame('pending', $delivery->fresh()->status->value);
        $this->assertSame(1, \DB::table('delivery_rejections')->count());
    }

    public function test_rejecting_my_accepted_job_releases_it_back_to_the_board(): void
    {
        [$delivery] = $this->poskoDelivery();
        $me = $this->driver();
        $other = $this->driver();

        $this->act($me);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/reject")->assertOk();

        $fresh = $delivery->fresh();
        $this->assertSame('pending', $fresh->status->value);
        $this->assertNull($fresh->driver_id);
        $this->assertNull($fresh->assigned_at);

        $this->act($other);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
    }

    public function test_reject_is_refused_after_pickup_and_for_jobs_of_other_drivers(): void
    {
        [$delivery] = $this->poskoDelivery();
        $me = $this->driver();
        $other = $this->driver();

        $this->act($me);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();

        $this->act($other);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/reject")->assertStatus(409)->assertJsonPath('error', 'job_taken');

        $this->act($me);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/reject")->assertStatus(422)->assertJsonPath('error', 'invalid_transition');
        $this->assertSame($me->id, $delivery->fresh()->driver_id);
    }

    // ---- mesin status -------------------------------------------------------------------------

    public function test_pickup_moves_accepted_to_picked_up_once(): void
    {
        [$delivery] = $this->poskoDelivery();
        $this->act($this->driver());

        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/accept")->assertOk();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")->assertOk()->assertJsonPath('status', 'picked_up');
        $this->assertNotNull($delivery->fresh()->picked_up_at);

        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")
            ->assertStatus(422)->assertJsonPath('error', 'invalid_transition')->assertJsonPath('from', 'picked_up');
    }

    public function test_skipping_a_status_is_422_and_someone_elses_job_is_403(): void
    {
        [$delivery] = $this->poskoDelivery();
        $driver = $this->driver();
        $this->act($driver);

        // Belum diterima siapa pun: bukan job-ku.
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")->assertForbidden();

        // Job milikku tetapi lompat dari pending ke picked_up lewat paksa data: tidak ada jalan di API,
        // maka uji mesin langsung: pending tidak boleh ke picked_up atau completed.
        $delivery->forceFill(['driver_id' => $driver->id])->save();
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")
            ->assertStatus(422)->assertJsonPath('error', 'invalid_transition')->assertJsonPath('from', 'pending')->assertJsonPath('to', 'picked_up');
        $this->assertSame('pending', $delivery->fresh()->status->value);

        $other = $this->driver();
        $this->act($other);
        $this->postJson("/api/v1/driver/jobs/{$delivery->id}/pickup")->assertForbidden();
    }

    public function test_completed_and_cancelled_are_terminal(): void
    {
        $enum = \App\Enums\DeliveryStatus::class;
        foreach ([$enum::Completed, $enum::Cancelled] as $terminal) {
            $this->assertSame([], $terminal->next());
        }
        $this->assertFalse($enum::Pending->canGoTo($enum::PickedUp));
        $this->assertFalse($enum::Pending->canGoTo($enum::Completed));
        $this->assertFalse($enum::PickedUp->canGoTo($enum::Accepted));
        $this->assertFalse($enum::PickedUp->canGoTo($enum::Pending));
        $this->assertTrue($enum::Accepted->canGoTo($enum::Pending));
    }

    public function test_the_state_machine_rejects_a_stale_in_memory_status(): void
    {
        [$delivery] = $this->poskoDelivery();
        $a = Delivery::findOrFail($delivery->id);
        $b = Delivery::findOrFail($delivery->id);
        $a->advance(\App\Enums\DeliveryStatus::Accepted, ['driver_id' => $this->driver()->id]);

        $this->expectException(\App\Exceptions\DeliveryError::class);
        $b->advance(\App\Enums\DeliveryStatus::Accepted, ['driver_id' => $this->driver()->id]); // b masih mengira pending
    }
}
