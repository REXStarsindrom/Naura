<?php

namespace Tests\Feature;

use App\Enums\UserRole;
use App\Models\OtpCode;
use App\Models\Participation;
use App\Models\User;
use App\Models\Wallet;
use App\Models\WalletEntry;
use App\Services\Otp\OtpSender;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\RateLimiter;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\Support\FakeOtpSender;
use Tests\TestCase;

class AkunTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    private function join(string $key = 'key-00000001'): void
    {
        $this->postJson('/api/v1/patungan/gula-1/join', ['qty' => 1], ['Idempotency-Key' => $key])->assertOk();
    }

    /** Warga dengan riwayat uang yang sudah selesai: top-up, join, lalu patungan batal dan dana kembali, lalu saldo nol. */
    private function userWithFinishedHistory(): User
    {
        $user = $this->warga(15500);
        $user->update(['name' => 'Bu Ani']);
        Sanctum::actingAs($user);
        $this->join();
        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();
        app(WalletService::class)->debit($user, 15500, 'withdraw_test');

        return $user->fresh();
    }

    public function test_it_needs_a_token(): void
    {
        $this->deleteJson('/api/v1/me')->assertUnauthorized();
    }

    public function test_deleting_wipes_personal_data_and_keeps_the_ledger(): void
    {
        $user = $this->userWithFinishedHistory();
        $phone = $user->phone;
        OtpCode::create(['phone' => $phone, 'code_hash' => 'x', 'expires_at' => now()->addMinutes(5), 'attempts' => 0]);
        $entries = WalletEntry::where('wallet_id', $user->wallet->id)->orderBy('id')->get(['amount', 'kind'])->toArray();
        $participations = Participation::where('user_id', $user->id)->count();
        $this->assertGreaterThan(2, count($entries));
        $this->assertSame(1, $participations);

        $this->deleteJson('/api/v1/me')->assertOk()->assertExactJson(['ok' => true]);

        $row = User::find($user->id);
        $this->assertNotNull($row, 'baris user tetap ada supaya ledger tidak yatim');
        $this->assertSame('', $row->name);
        $this->assertNull($row->rt_id);
        $this->assertNull($row->phone_verified_at);
        $this->assertNotNull($row->deleted_at);
        $this->assertStringNotContainsString(substr($phone, -6), $row->phone);
        $this->assertDatabaseMissing('users', ['phone' => $phone]);
        $this->assertSame(0, $user->tokens()->count());
        $this->assertSame(0, OtpCode::where('phone', $phone)->count());

        // Ledger dan riwayat utuh dan masih menjumlah ke nol.
        $this->assertSame($entries, WalletEntry::where('wallet_id', $user->wallet->id)->orderBy('id')->get(['amount', 'kind'])->toArray());
        $this->assertSame(0, (int) WalletEntry::where('wallet_id', $user->wallet->id)->sum('amount'));
        $this->assertSame($participations, Participation::where('user_id', $user->id)->count());
    }

    public function test_it_is_refused_while_a_participation_is_still_held(): void
    {
        $user = $this->warga(15500);
        Sanctum::actingAs($user);
        $this->join();
        $this->assertSame(0, app(WalletService::class)->balance($user));

        $this->deleteJson('/api/v1/me')
            ->assertStatus(409)
            ->assertJsonPath('error', 'account_has_active_participation')
            ->assertJsonPath('reasons', ['account_has_active_participation'])
            ->assertJsonPath('active_participations', 1)
            ->assertJsonPath('balance', 0);

        $this->assertNull($user->fresh()->deleted_at);
        $this->assertSame($user->phone, $user->fresh()->phone);
    }

    public function test_it_is_refused_while_the_wallet_has_balance(): void
    {
        $user = $this->warga(25000);
        $user->update(['name' => 'Bu Ani']);
        Sanctum::actingAs($user);

        $this->deleteJson('/api/v1/me')
            ->assertStatus(409)
            ->assertJsonPath('error', 'account_wallet_not_empty')
            ->assertJsonPath('reasons', ['account_wallet_not_empty'])
            ->assertJsonPath('balance', 25000)
            ->assertJsonPath('active_participations', 0);

        $fresh = $user->fresh();
        $this->assertSame('Bu Ani', $fresh->name);
        $this->assertNotNull($fresh->rt_id);
        $this->assertNull($fresh->deleted_at);
        $this->assertSame(25000, app(WalletService::class)->balance($user));
    }

    public function test_both_reasons_are_reported_together(): void
    {
        $user = $this->warga(20000);
        Sanctum::actingAs($user);
        $this->join();

        $this->deleteJson('/api/v1/me')
            ->assertStatus(409)
            ->assertJsonPath('error', 'account_has_active_participation')
            ->assertJsonPath('reasons', ['account_has_active_participation', 'account_wallet_not_empty'])
            ->assertJsonPath('balance', 4500);
    }

    public function test_a_refunded_participation_does_not_block_but_the_refund_balance_does(): void
    {
        $user = $this->warga(15500);
        Sanctum::actingAs($user);
        $this->join();
        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();

        $this->assertSame('refunded', Participation::where('user_id', $user->id)->value('status'));
        $this->deleteJson('/api/v1/me')
            ->assertStatus(409)
            ->assertJsonPath('reasons', ['account_wallet_not_empty'])
            ->assertJsonPath('balance', 15500);
    }

    public function test_the_token_stops_working_after_deletion(): void
    {
        $user = $this->warga();
        $token = $user->createToken('mobile')->plainTextToken;
        $other = $user->createToken('tablet')->plainTextToken;

        $this->withToken($token)->getJson('/api/v1/me')->assertOk();
        $this->withToken($token)->deleteJson('/api/v1/me')->assertOk();

        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/me')->assertUnauthorized();
        $this->app['auth']->forgetGuards();
        $this->withToken($other)->getJson('/api/v1/me')->assertUnauthorized();
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->deleteJson('/api/v1/me')->assertUnauthorized();
    }

    public function test_it_cannot_touch_anyone_elses_account(): void
    {
        $mine = $this->warga();
        $theirs = $this->warga(5000);
        $theirs->update(['name' => 'Bu Rina']);
        $theirToken = $theirs->createToken('mobile')->plainTextToken;
        Sanctum::actingAs($mine);

        $this->deleteJson('/api/v1/me')->assertOk();
        // Tidak ada rute yang menerima id akun.
        $this->deleteJson("/api/v1/me/{$theirs->id}")->assertNotFound();
        $this->deleteJson("/api/v1/users/{$theirs->id}")->assertNotFound();

        $fresh = $theirs->fresh();
        $this->assertSame('Bu Rina', $fresh->name);
        $this->assertNull($fresh->deleted_at);
        $this->assertSame(1, $theirs->tokens()->count());
        $this->assertSame(5000, app(WalletService::class)->balance($theirs));
        $this->app['auth']->forgetGuards();
        $this->withToken($theirToken)->getJson('/api/v1/me')->assertOk();
    }

    public function test_the_same_phone_can_register_again_as_a_new_account(): void
    {
        $sender = new FakeOtpSender;
        $this->app->instance(OtpSender::class, $sender);
        $old = $this->warga();
        $phone = $old->phone;
        Sanctum::actingAs($old);
        $this->deleteJson('/api/v1/me')->assertOk();
        $this->app['auth']->forgetGuards();

        $this->postJson('/api/v1/auth/otp/request', ['phone' => $phone])->assertOk();
        $new = $this->postJson('/api/v1/auth/otp/verify', ['phone' => $phone, 'code' => $sender->code])->assertOk();

        $this->assertNotSame($old->id, $new->json('user.id'));
        $this->assertSame($phone, $new->json('user.phone'));
        $this->assertTrue($new->json('user.needs_profile'));
    }

    public function test_a_deleted_row_cannot_be_logged_into_by_its_placeholder_phone(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);
        $this->deleteJson('/api/v1/me')->assertOk();

        $this->postJson('/api/v1/auth/otp/request', ['phone' => User::find($user->id)->phone])->assertStatus(422);
    }

    public function test_the_wallet_survives_with_a_zero_balance_and_the_row_demotes_to_warga(): void
    {
        $seller = User::factory()->role(UserRole::Penjual)->create();
        Sanctum::actingAs($seller);

        $this->deleteJson('/api/v1/me')->assertOk();

        $this->assertSame('warga', $seller->fresh()->role->value);
        $this->assertSame(1, Wallet::where('user_id', $seller->id)->count());
    }

    public function test_repeated_attempts_are_throttled_on_their_own_counter(): void
    {
        $user = $this->warga(25000);
        Sanctum::actingAs($user);
        // Hitungan throttle bernomor milik rute lain (kunci per user, tanpa prefiks) tidak boleh ikut terhitung.
        RateLimiter::hit(sha1((string) $user->id), 60);

        foreach (range(1, 5) as $_) {
            $this->deleteJson('/api/v1/me')->assertStatus(409);
        }
        $this->deleteJson('/api/v1/me')->assertStatus(429);
    }
}
