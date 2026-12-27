<?php

namespace Tests\Feature;

use App\Models\Patungan;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

/**
 * App membaca closes_at lewat DateTime.parse, jadi JSON harus membawa offset yang jelas.
 * Eloquent memakai toJSON() (UTC, akhiran Z), apa pun APP_TIMEZONE.
 */
class TimezoneTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    private string $originalTimezone;

    protected function setUp(): void
    {
        parent::setUp();
        $this->originalTimezone = date_default_timezone_get();
        $this->seedData();
    }

    protected function tearDown(): void
    {
        date_default_timezone_set($this->originalTimezone);
        parent::tearDown();
    }

    public function test_closes_at_is_sent_in_utc_with_z_even_when_the_app_runs_in_jakarta(): void
    {
        date_default_timezone_set('Asia/Jakarta');
        Patungan::whereKey('gula-1')->update(['closes_at' => Carbon::parse('2026-12-28 20:00:00', 'Asia/Jakarta')]);
        Sanctum::actingAs($this->warga());

        $closesAt = $this->getJson('/api/v1/patungan/gula-1')->assertOk()->json('closes_at');

        // 20.00 WIB = 13.00 UTC. Kalau berubah jadi "+07:00" atau tanpa offset, app salah menampilkan jamnya.
        $this->assertSame('2026-12-28T13:00:00.000000Z', $closesAt);
    }
}
