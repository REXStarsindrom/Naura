<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\Otp\OtpSender;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Routing\Middleware\ThrottleRequests;
use RuntimeException;
use Tests\Concerns\MakesUsers;
use Tests\Support\FakeOtpSender;
use Tests\TestCase;

class AuthOtpTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    private FakeOtpSender $sender;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        $this->sender = new FakeOtpSender;
        $this->app->instance(OtpSender::class, $this->sender);
    }

    private function requestCode(string $phone = '0812-3456-7890'): string
    {
        $this->postJson('/api/v1/auth/otp/request', ['phone' => $phone])->assertOk();

        return $this->sender->code;
    }

    public function test_request_normalizes_the_phone_and_sends_a_six_digit_code(): void
    {
        $this->requestCode('0812-3456-7890');

        $this->assertSame('+6281234567890', $this->sender->phone);
        $this->assertMatchesRegularExpression('/^\d{6}$/', $this->sender->code);
    }

    public function test_invalid_phone_is_422(): void
    {
        foreach (['abc', '12345', '+1 202 555 0100', ''] as $bad) {
            $this->postJson('/api/v1/auth/otp/request', ['phone' => $bad])->assertStatus(422);
        }
        $this->assertNull($this->sender->code);
    }

    public function test_verify_creates_the_user_and_the_token_works(): void
    {
        $code = $this->requestCode();

        $response = $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => $code])
            ->assertOk()
            ->assertJsonPath('user.role', 'warga')
            ->assertJsonPath('user.needs_profile', true);

        $this->withToken($response->json('token'))
            ->getJson('/api/v1/me')
            ->assertOk()
            ->assertJsonPath('phone', '+6281234567890');
    }

    public function test_the_same_phone_logs_in_to_the_same_account(): void
    {
        $first = $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => $this->requestCode()]);
        $second = $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => $this->requestCode()]);

        $this->assertSame($first->json('user.id'), $second->json('user.id'));
        $this->assertSame(1, User::count());
    }

    public function test_wrong_code_is_rejected_and_no_user_is_created(): void
    {
        $this->requestCode();

        $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => '000000'])
            ->assertStatus(422)
            ->assertExactJson(['error' => 'otp_invalid']);

        $this->assertSame(0, User::count());
    }

    public function test_code_is_used_once(): void
    {
        $code = $this->requestCode();
        $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => $code])->assertOk();

        $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => $code])
            ->assertStatus(422);
    }

    public function test_five_wrong_guesses_lock_the_code_even_for_the_right_answer(): void
    {
        $this->withoutMiddleware(ThrottleRequests::class);
        $code = $this->requestCode();

        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => '000000'])
                ->assertStatus(422);
        }

        $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => $code])
            ->assertStatus(429)
            ->assertExactJson(['error' => 'otp_locked']);
    }

    public function test_code_expires_after_five_minutes(): void
    {
        $code = $this->requestCode();

        $this->travel(6)->minutes();

        $this->postJson('/api/v1/auth/otp/verify', ['phone' => '081234567890', 'code' => $code])
            ->assertStatus(422)
            ->assertExactJson(['error' => 'otp_expired']);
    }

    public function test_requesting_otp_is_rate_limited_per_phone(): void
    {
        for ($i = 0; $i < 5; $i++) {
            $this->postJson('/api/v1/auth/otp/request', ['phone' => '081234567890'])->assertOk();
        }

        $this->postJson('/api/v1/auth/otp/request', ['phone' => '081234567890'])->assertStatus(429);
    }

    public function test_fixed_code_works_locally_but_is_ignored_in_production(): void
    {
        config(['naura.otp_fixed_code' => '111111']);

        $this->requestCode();
        $this->assertSame('111111', $this->sender->code);

        $this->app->detectEnvironment(fn () => 'production');
        $this->requestCode('0899-0000-1111');
        $this->assertNotNull($this->sender->code);
        $this->assertNotSame('111111', $this->sender->code);
    }

    public function test_production_has_no_default_sender_so_codes_never_reach_the_log(): void
    {
        $this->app->forgetInstance(OtpSender::class);
        $this->app->detectEnvironment(fn () => 'production');

        $this->expectException(RuntimeException::class);
        $this->app->make(OtpSender::class);
    }
}
