<?php

namespace Tests\Feature;

use App\Enums\UserRole;
use App\Exceptions\RoutingUnavailable;
use App\Models\DeliveryStop;
use App\Models\DriverProfile;
use App\Models\User;
use App\Services\Routing\FakeRoutingService;
use App\Services\Routing\OsrmRoutingService;
use App\Services\Routing\RoutingService;
use App\Support\Polyline;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesDeliveries;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class RoutingTest extends TestCase
{
    use MakesDeliveries, MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    private function osrm(): OsrmRoutingService
    {
        return new OsrmRoutingService('http://osrm.test');
    }

    // ---- Polyline + OSRM (Http::fake) -------------------------------------------------------

    public function test_polyline_matches_the_documented_google_example(): void
    {
        $this->assertSame('_p~iF~ps|U_ulLnnqC_mqNvxq`@', Polyline::encode([[38.5, -120.2], [40.7, -120.95], [43.252, -126.453]]));
    }

    public function test_osrm_route_sends_lng_lat_pairs_and_parses_the_answer(): void
    {
        Http::fake(['osrm.test/*' => Http::response([
            'code' => 'Ok',
            'routes' => [[
                'distance' => 1234.4, 'duration' => 301.6, 'geometry' => 'abc~@',
                'legs' => [['distance' => 800.2, 'duration' => 200.4], ['distance' => 434.2, 'duration' => 101.2]],
            ]],
            'waypoints' => [],
        ])]);

        $result = $this->osrm()->route([[-6.9339, 107.6047], [-6.93, 107.61], [-6.92, 107.62]]);

        $this->assertSame('abc~@', $result->polyline);
        $this->assertSame(1234, $result->distanceM);
        $this->assertSame(302, $result->durationS);
        $this->assertSame([['distance_m' => 800, 'duration_s' => 200], ['distance_m' => 434, 'duration_s' => 101]], $result->legs);

        Http::assertSent(function (Request $request) {
            parse_str((string) parse_url($request->url(), PHP_URL_QUERY), $q);

            return str_starts_with($request->url(), 'http://osrm.test/route/v1/driving/107.604700,-6.933900;107.610000,-6.930000;107.620000,-6.920000?')
                && $q['overview'] === 'full' && $q['geometries'] === 'polyline' && $q['steps'] === 'false';
        });
    }

    public function test_osrm_trip_returns_the_visiting_order_from_waypoint_index(): void
    {
        // Titik input 0..3; OSRM mengunjungi 0, 2, 3, 1.
        Http::fake(['osrm.test/*' => Http::response([
            'code' => 'Ok',
            'waypoints' => [
                ['waypoint_index' => 0, 'trips_index' => 0],
                ['waypoint_index' => 3, 'trips_index' => 0],
                ['waypoint_index' => 1, 'trips_index' => 0],
                ['waypoint_index' => 2, 'trips_index' => 0],
            ],
            'trips' => [['distance' => 1, 'duration' => 1, 'geometry' => '']],
        ])]);

        $order = $this->osrm()->trip([[-6.93, 107.60], [-6.94, 107.61], [-6.95, 107.62], [-6.96, 107.63]]);

        $this->assertSame([0, 2, 3, 1], $order);
        Http::assertSent(function (Request $request) {
            parse_str((string) parse_url($request->url(), PHP_URL_QUERY), $q);

            return str_contains($request->url(), '/trip/v1/driving/') && $q['roundtrip'] === 'true' && $q['source'] === 'first';
        });
    }

    public function test_osrm_failures_become_routing_unavailable(): void
    {
        Http::fake(['osrm.test/route/*' => Http::response(['code' => 'NoRoute', 'message' => 'x'], 400)]);
        try {
            $this->osrm()->route([[-6.9, 107.6], [-6.8, 107.7]]);
            $this->fail('NoRoute harus ditolak');
        } catch (RoutingUnavailable $e) {
            $this->assertStringContainsString('NoRoute', $e->getMessage());
        }

        Http::fake(['osrm.test/*' => Http::response('boom', 500)]);
        $this->expectException(RoutingUnavailable::class);
        $this->osrm()->trip([[-6.9, 107.6], [-6.8, 107.7]]);
    }

    public function test_osrm_unreachable_or_unconfigured_is_routing_unavailable(): void
    {
        Http::fake(fn () => throw new ConnectionException('timeout'));
        $this->assertThrows(fn () => $this->osrm()->route([[-6.9, 107.6], [-6.8, 107.7]]), RoutingUnavailable::class);

        config(['delivery.osrm_url' => null]);
        $this->assertThrows(fn () => (new OsrmRoutingService)->route([[-6.9, 107.6], [-6.8, 107.7]]), RoutingUnavailable::class);
    }

    public function test_the_fake_is_bound_in_testing(): void
    {
        $this->assertInstanceOf(FakeRoutingService::class, app(RoutingService::class));
    }

    /**
     * Container menyimpan hasil pembacaan atribut #[Bind] pada resolusi pertama, jadi environment harus
     * diganti SEBELUM RoutingService pertama kali di-resolve (bukan sesudah test lain meresolve-nya).
     */
    public function test_osrm_is_bound_outside_testing(): void
    {
        $this->app->detectEnvironment(fn () => 'local');

        $this->assertInstanceOf(OsrmRoutingService::class, $this->app->make(RoutingService::class));
    }

    // ---- GET deliveries/{id}/route ----------------------------------------------------------

    private function threeStopJob(): array
    {
        [$delivery, $users] = $this->houseDelivery(3);
        $driver = $this->driver();
        $this->pickedUp($delivery, $driver);

        return [$delivery->fresh(), $driver, $users];
    }

    public function test_driver_gets_polyline_distance_eta_and_stops_in_visiting_order(): void
    {
        [$delivery, $driver] = $this->threeStopJob();
        $driver->driverProfile->forceFill(['last_lat' => -6.9360, 'last_lng' => 107.6050])->save();
        $stops = $delivery->stops;
        // Susun ulang supaya urutan trip (tetangga terdekat dari driver) beda dari seq.
        $stops[0]->update(['lat' => -6.9000, 'lng' => 107.6500]);

        Sanctum::actingAs($driver->fresh());
        $json = $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->json();

        $this->assertSame('driver', $json['origin']['source']);
        $this->assertEqualsWithDelta(-6.936, $json['origin']['lat'], 0.00001);
        $this->assertNotSame('', $json['polyline']);
        $this->assertGreaterThan(0, $json['distance_m']);
        $this->assertGreaterThan(0, $json['duration_s']);
        $this->assertStringEndsWith('Z', $json['eta_at']);

        $ids = array_column($json['stops'], 'id');
        $this->assertSame([$stops[1]->id, $stops[2]->id, $stops[0]->id], $ids, 'urutan kunjungan, bukan urutan seq');
        $etas = array_column($json['stops'], 'eta_s');
        $this->assertSame($etas, collect($etas)->sort()->values()->all(), 'ETA naik menurut urutan kunjungan');
        $this->assertSame($json['duration_s'], end($etas));
    }

    public function test_origin_is_the_posko_when_the_driver_has_no_position_yet(): void
    {
        [$delivery, $driver] = $this->threeStopJob();

        Sanctum::actingAs($driver->fresh());
        $json = $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->json();

        $this->assertSame('posko', $json['origin']['source']);
        $this->assertEqualsWithDelta(-6.9339, $json['origin']['lat'], 0.00001);
    }

    public function test_route_is_cached_so_osrm_is_not_asked_twice(): void
    {
        [$delivery, $driver] = $this->threeStopJob();
        $this->app->bind(RoutingService::class, OsrmRoutingService::class);
        config(['delivery.osrm_url' => 'http://osrm.test']);
        Http::fake([
            'osrm.test/trip/*' => Http::response(['code' => 'Ok', 'waypoints' => [
                ['waypoint_index' => 0], ['waypoint_index' => 1], ['waypoint_index' => 2], ['waypoint_index' => 3],
            ]]),
            'osrm.test/route/*' => Http::response(['code' => 'Ok', 'routes' => [[
                'distance' => 3000, 'duration' => 600, 'geometry' => '_p~iF~ps|U',
                'legs' => [['distance' => 1000, 'duration' => 200], ['distance' => 1000, 'duration' => 200], ['distance' => 1000, 'duration' => 200]],
            ]]]),
        ]);

        Sanctum::actingAs($driver->fresh());
        $first = $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->json();
        $second = $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->json();

        Http::assertSentCount(2); // satu trip + satu route, lalu dari cache
        $this->assertSame('_p~iF~ps|U', $first['polyline']);
        $this->assertSame($first['polyline'], $second['polyline']);
        $this->assertSame([200, 400, 600], array_column($second['stops'], 'eta_s'));
    }

    public function test_route_is_recomputed_when_the_remaining_stops_change(): void
    {
        [$delivery, $driver] = $this->threeStopJob();
        $fake = new FakeRoutingService;
        $this->app->instance(RoutingService::class, $fake);

        Sanctum::actingAs($driver->fresh());
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk();
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk();
        $this->assertSame(1, $fake->routeCalls);

        $delivery->stops[0]->update(['status' => 'delivered']);
        $json = $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->json();
        $this->assertSame(2, $fake->routeCalls);
        $this->assertCount(2, $json['stops']);
    }

    public function test_a_single_stop_skips_trip_and_a_finished_job_has_no_route(): void
    {
        [$delivery, $opener] = $this->poskoDelivery();
        $driver = $this->driver();
        $this->pickedUp($delivery, $driver);
        $fake = new FakeRoutingService;
        $this->app->instance(RoutingService::class, $fake);

        Sanctum::actingAs($driver->fresh());
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->assertJsonCount(1, 'stops');
        $this->assertSame(0, $fake->tripCalls);
        $this->assertSame(1, $fake->routeCalls);

        DeliveryStop::query()->update(['status' => 'delivered']);
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()
            ->assertExactJson(['origin' => null, 'polyline' => null, 'distance_m' => 0, 'duration_s' => 0, 'eta_at' => null, 'stops' => []]);
    }

    public function test_participants_see_only_their_own_stop_while_driver_and_admin_see_all(): void
    {
        [$delivery, $driver, $users] = $this->threeStopJob();
        $mine = $delivery->stops->firstWhere('user_id', $users[1]->id);

        Sanctum::actingAs($users[1]);
        $json = $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->json();
        $this->assertSame([$mine->id], array_column($json['stops'], 'id'));
        $this->assertNotEmpty($json['polyline']);

        Sanctum::actingAs($driver->fresh());
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->assertJsonCount(3, 'stops');

        Sanctum::actingAs(User::factory()->role(UserRole::Admin)->create());
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk()->assertJsonCount(3, 'stops');
    }

    public function test_everyone_else_gets_403_and_anonymous_gets_401(): void
    {
        [$delivery] = $this->threeStopJob();
        $otherDriver = $this->driver();
        $stranger = $this->warga();
        $penjual = User::factory()->role(UserRole::Penjual)->create();

        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertUnauthorized();
        foreach ([$otherDriver, $stranger, $penjual] as $who) {
            Sanctum::actingAs($who->fresh());
            $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertForbidden();
        }

        Sanctum::actingAs($stranger);
        $this->getJson('/api/v1/deliveries/9999/route')->assertNotFound();
    }

    public function test_osrm_being_down_is_a_clean_503(): void
    {
        [$delivery, $driver] = $this->threeStopJob();
        $this->app->bind(RoutingService::class, OsrmRoutingService::class);
        config(['delivery.osrm_url' => 'http://osrm.test']);
        Http::fake(['osrm.test/*' => Http::response('down', 503)]);

        Sanctum::actingAs($driver->fresh());
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertStatus(503)->assertExactJson(['error' => 'routing_unavailable']);
    }

    public function test_a_failed_route_is_not_cached(): void
    {
        [$delivery, $driver] = $this->threeStopJob();
        $this->app->bind(RoutingService::class, OsrmRoutingService::class);
        config(['delivery.osrm_url' => 'http://osrm.test']);
        Http::fakeSequence('osrm.test/*')->push('down', 503);

        Sanctum::actingAs($driver->fresh());
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertStatus(503);

        $this->app->instance(RoutingService::class, new FakeRoutingService);
        $this->getJson("/api/v1/deliveries/{$delivery->id}/route")->assertOk();
    }
}
