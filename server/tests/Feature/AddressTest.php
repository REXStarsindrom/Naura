<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class AddressTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    public function test_address_is_saved_and_shows_up_in_me(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);

        $this->getJson('/api/v1/me/address')->assertOk()->assertExactJson(['address' => null]);
        $this->getJson('/api/v1/me')->assertJsonPath('address', null);

        $this->putJson('/api/v1/me/address', ['lat' => -6.9339, 'lng' => 107.6047, 'text' => '  Jl. Tegallega No. 5, RT 05  '])
            ->assertOk()
            ->assertExactJson(['address' => ['lat' => -6.9339, 'lng' => 107.6047, 'text' => 'Jl. Tegallega No. 5, RT 05']]);

        $this->getJson('/api/v1/me')->assertJsonPath('address.lat', -6.9339)->assertJsonPath('address.text', 'Jl. Tegallega No. 5, RT 05');

        $this->putJson('/api/v1/me/address', ['lat' => -6.9, 'lng' => 107.6, 'text' => 'Pindah rumah'])->assertOk();
        $this->assertSame('Pindah rumah', $user->fresh()->address_text);
    }

    public function test_coordinates_must_be_inside_indonesia(): void
    {
        Sanctum::actingAs($this->warga());

        foreach ([[-11.01, 107], [6.01, 107], [0, 94.99], [0, 141.01], [51.5, -0.12], [0, 0]] as [$lat, $lng]) {
            $this->putJson('/api/v1/me/address', ['lat' => $lat, 'lng' => $lng, 'text' => 'Di luar negeri'])->assertStatus(422);
        }
        foreach ([[-11, 95], [6, 141]] as [$lat, $lng]) {
            $this->putJson('/api/v1/me/address', ['lat' => $lat, 'lng' => $lng, 'text' => 'Batas tepat'])->assertOk();
        }
    }

    public function test_address_rejects_missing_or_bad_fields(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);

        $this->putJson('/api/v1/me/address', ['lat' => -6.9, 'lng' => 107.6])->assertStatus(422)->assertJsonValidationErrors('text');
        $this->putJson('/api/v1/me/address', ['lat' => 'abc', 'lng' => 107.6, 'text' => 'Jl. Anu'])->assertStatus(422);
        $this->putJson('/api/v1/me/address', ['lat' => -6.9, 'text' => 'Jl. Anu'])->assertStatus(422);
        $this->putJson('/api/v1/me/address', ['lat' => -6.9, 'lng' => 107.6, 'text' => str_repeat('a', 256)])->assertStatus(422);
        $this->assertNull($user->fresh()->address_lat);
    }

    public function test_address_needs_a_token_and_is_private_per_user(): void
    {
        $this->putJson('/api/v1/me/address', ['lat' => -6.9, 'lng' => 107.6, 'text' => 'Jl. Anu'])->assertUnauthorized();

        $a = $this->warga();
        $b = $this->warga();
        Sanctum::actingAs($a);
        $this->putJson('/api/v1/me/address', ['lat' => -6.9, 'lng' => 107.6, 'text' => 'Rumah A'])->assertOk();

        Sanctum::actingAs($b);
        $this->getJson('/api/v1/me/address')->assertExactJson(['address' => null]);
    }

    public function test_posko_coordinates_already_live_on_the_rt_and_are_served(): void
    {
        Sanctum::actingAs($this->warga());

        $rt = collect($this->getJson('/api/v1/rts')->assertOk()->json())->firstWhere('name', 'RT 05 / RW 03');
        $this->assertEqualsWithDelta(-6.9339, $rt['posko_lat'], 0.0001);
        $this->assertEqualsWithDelta(107.6047, $rt['posko_lng'], 0.0001);
    }
}
