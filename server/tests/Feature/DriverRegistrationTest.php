<?php

namespace Tests\Feature;

use App\Enums\UserRole;
use App\Models\DriverProfile;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesDeliveries;
use Tests\Concerns\MakesUsers;
use Tests\Concerns\UsesPrivateDisk;
use Tests\TestCase;

class DriverRegistrationTest extends TestCase
{
    use MakesDeliveries, MakesUsers, RefreshDatabase, UsesPrivateDisk;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        $this->usePrivateDisk();
    }

    private function register(array $overrides = [], ?User $as = null)
    {
        // fresh(): tiap permintaan nyata membawa instance user baru, relasi tidak terbawa dari permintaan sebelumnya.
        Sanctum::actingAs(($as ?? $this->warga())->fresh());

        return $this->post('/api/v1/driver/register', $overrides + [
            'vehicle' => 'Honda Beat',
            'plate' => 'd 1234 abc',
            'ktp' => UploadedFile::fake()->image('ktp.jpg', 300, 200),
        ], ['Accept' => 'application/json']);
    }

    public function test_registration_stores_the_profile_and_the_ktp_on_the_private_disk(): void
    {
        $user = $this->warga();
        $this->register(as: $user)
            ->assertCreated()
            ->assertExactJson(['status' => 'pending', 'vehicle' => 'Honda Beat', 'plate' => 'D 1234 ABC', 'verified_at' => null]);

        $profile = DriverProfile::where('user_id', $user->id)->firstOrFail();
        Storage::disk('private')->assertExists($profile->ktp_path);
        $this->assertSame(UserRole::Warga, $user->fresh()->role, 'peran baru berubah setelah diverifikasi admin');
        $this->assertFalse($profile->is_online);
        $this->assertArrayNotHasKey('ktp_path', $profile->toArray());
    }

    public function test_registration_validates_input(): void
    {
        $this->register(['plate' => 'bukan plat'])->assertStatus(422)->assertJsonValidationErrors('plate');
        $this->register(['vehicle' => ''])->assertStatus(422)->assertJsonValidationErrors('vehicle');
        $this->register(['ktp' => UploadedFile::fake()->create('ktp.pdf', 10, 'application/pdf')])->assertStatus(422)->assertJsonValidationErrors('ktp');
        $this->register(['ktp' => UploadedFile::fake()->image('besar.jpg')->size(6000)])->assertStatus(422)->assertJsonValidationErrors('ktp');
        $this->assertSame(0, DriverProfile::count());
    }

    public function test_resubmitting_while_pending_replaces_the_data_and_the_old_ktp(): void
    {
        $user = $this->warga();
        $this->register(as: $user)->assertCreated();
        $old = DriverProfile::firstOrFail()->ktp_path;

        $this->register(['vehicle' => 'Yamaha Mio'], as: $user)->assertOk()->assertJsonPath('vehicle', 'Yamaha Mio');

        $this->assertSame(1, DriverProfile::count());
        Storage::disk('private')->assertMissing($old);
        Storage::disk('private')->assertExists(DriverProfile::firstOrFail()->ktp_path);
    }

    public function test_a_verified_driver_cannot_register_again_and_other_roles_cannot_register(): void
    {
        $driver = $this->driver();
        $this->register(as: $driver)->assertStatus(409)->assertJsonPath('error', 'already_verified');

        $this->register(as: User::factory()->role(UserRole::Penjual)->create())->assertForbidden();
        $this->register(as: User::factory()->role(UserRole::Admin)->create())->assertForbidden();
    }

    public function test_registration_needs_a_token(): void
    {
        $this->postJson('/api/v1/driver/register')->assertUnauthorized();
        $this->getJson('/api/v1/driver/registration')->assertUnauthorized();
    }

    public function test_registration_status_goes_none_pending_verified(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/driver/registration')->assertOk()->assertJsonPath('status', 'none');

        $this->register(as: $user)->assertCreated();
        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/driver/registration')->assertJsonPath('status', 'pending');

        $this->artisan('driver:verify', ['phone' => $user->phone])->assertSuccessful();
        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/driver/registration')->assertJsonPath('status', 'verified');
    }

    public function test_unverified_or_wrong_role_gets_403_on_every_driver_endpoint(): void
    {
        $pending = $this->driver(verified: false);
        $warga = $this->warga();
        $penjual = User::factory()->role(UserRole::Penjual)->create();
        $admin = User::factory()->role(UserRole::Admin)->create();

        $calls = [
            ['get', 'profile'], ['post', 'online'], ['post', 'offline'], ['post', 'location'],
            ['get', 'jobs'], ['get', 'jobs/mine'], ['get', 'jobs/1'], ['post', 'jobs/1/accept'],
            ['post', 'jobs/1/reject'], ['post', 'jobs/1/pickup'], ['post', 'stops/1/arrive'],
            ['post', 'stops/1/handover'], ['post', 'stops/1/cod'], ['get', 'earnings'],
            ['get', 'remittances'], ['post', 'remittances'],
        ];

        foreach ([$pending, $warga, $penjual, $admin] as $who) {
            Sanctum::actingAs($who);
            foreach ($calls as [$method, $path]) {
                $this->{$method.'Json'}("/api/v1/driver/{$path}")->assertForbidden();
            }
        }

        Sanctum::actingAs($pending);
        $this->getJson('/api/v1/driver/profile')->assertJsonPath('error', 'driver_not_verified');
    }

    public function test_verify_command_flips_the_role_once_and_is_safe_to_repeat(): void
    {
        $user = $this->warga();
        $this->register(as: $user)->assertCreated();

        $this->artisan('driver:verify', ['phone' => $user->phone])->assertSuccessful();
        $verifiedAt = DriverProfile::firstOrFail()->verified_at;
        $this->assertSame(UserRole::MitraAntar, $user->fresh()->role);

        $this->travel(1)->hours();
        $this->artisan('driver:verify', ['phone' => $user->phone])->assertSuccessful();
        $this->assertTrue($verifiedAt->equalTo(DriverProfile::firstOrFail()->verified_at), 'verified_at tidak bergeser');

        Sanctum::actingAs($user->fresh());
        $this->getJson('/api/v1/driver/profile')->assertOk()->assertJsonPath('is_online', false);
    }

    public function test_verify_command_rejects_unknown_numbers_and_non_applicants(): void
    {
        $this->artisan('driver:verify', ['phone' => '081234567890'])->assertFailed();
        $this->artisan('driver:verify', ['phone' => $this->warga()->phone])->assertFailed();
    }

    public function test_verify_command_will_not_demote_an_admin(): void
    {
        $admin = User::factory()->role(UserRole::Admin)->create();
        DriverProfile::create(['user_id' => $admin->id, 'vehicle' => 'x', 'plate' => 'D 1', 'ktp_path' => 'ktp/x.jpg']);

        $this->artisan('driver:verify', ['phone' => $admin->phone])->assertFailed();
        $this->assertSame(UserRole::Admin, $admin->fresh()->role);
    }
}
