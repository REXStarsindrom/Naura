<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class MeTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    public function test_endpoints_need_a_token(): void
    {
        $this->getJson('/api/v1/me')->assertUnauthorized();
        $this->getJson('/api/v1/patungan')->assertUnauthorized();
        $this->getJson('/api/v1/wallet')->assertUnauthorized();
    }

    public function test_profile_is_completed_with_name_and_rt(): void
    {
        $user = User::factory()->create(['name' => '', 'rt_id' => null]);
        Sanctum::actingAs($user);

        $this->getJson('/api/v1/me')->assertJsonPath('needs_profile', true);

        $this->patchJson('/api/v1/me', ['name' => 'Bu Ani', 'rt_id' => $this->rtId('RT 04 / RW 03')])
            ->assertOk()
            ->assertJsonPath('name', 'Bu Ani')
            ->assertJsonPath('rt.name', 'RT 04 / RW 03')
            ->assertJsonPath('needs_profile', false);
    }

    public function test_profile_rejects_bad_input(): void
    {
        Sanctum::actingAs($this->warga());

        $this->patchJson('/api/v1/me', ['name' => 'A', 'rt_id' => $this->rtId()])->assertStatus(422);
        $this->patchJson('/api/v1/me', ['name' => 'Bu Ani', 'rt_id' => 9999])->assertStatus(422);
        $this->patchJson('/api/v1/me', ['name' => 'Bu Ani'])->assertStatus(422);
    }

    public function test_logout_revokes_the_token(): void
    {
        $token = $this->warga()->createToken('mobile')->plainTextToken;

        $this->withToken($token)->getJson('/api/v1/me')->assertOk();
        $this->withToken($token)->postJson('/api/v1/logout')->assertOk();

        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/me')->assertUnauthorized();
    }

    public function test_rts_are_listed_for_the_profile_screen(): void
    {
        Sanctum::actingAs($this->warga());

        $this->getJson('/api/v1/rts')->assertOk()->assertJsonCount(3);
    }
}
