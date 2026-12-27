<?php

namespace Tests\Feature;

use App\Models\Payment;
use App\Models\User;
use App\Models\WalletEntry;
use App\Payments\Charge;
use App\Payments\FakePaymentGateway;
use App\Payments\PaymentGateway;
use App\Payments\WebhookEvent;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use RuntimeException;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class PaymentWebhookTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    private const SECRET = 'test-webhook-secret';

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        config(['naura.payments.webhook_secret' => self::SECRET]);
    }

    private function intent(User $user, int $amount = 50000): Payment
    {
        Sanctum::actingAs($user);
        $id = $this->postJson('/api/v1/wallet/topup-intent', ['amount' => $amount])->assertCreated()->json('payment.id');

        return Payment::findOrFail($id);
    }

    /** @param array<string, mixed> $payload */
    private function webhook(array $payload, ?string $signature = 'sign', ?string $raw = null): TestResponse
    {
        $raw ??= json_encode($payload);
        $server = ['CONTENT_TYPE' => 'application/json', 'HTTP_ACCEPT' => 'application/json'];
        if ($signature !== null) {
            $server['HTTP_X_FAKE_SIGNATURE'] = $signature === 'sign' ? (new FakePaymentGateway(self::SECRET))->sign($raw) : $signature;
        }

        return $this->call('POST', '/api/v1/payments/webhook', [], [], [], $server, $raw);
    }

    /** @return array<string, mixed> */
    private function paid(Payment $p, string $event = 'evt-1', ?int $amount = null, string $status = 'paid'): array
    {
        return ['event_id' => $event, 'reference' => $p->reference, 'status' => $status, 'amount' => $amount ?? $p->amount];
    }

    public function test_topup_intent_creates_a_pending_payment_and_does_not_credit(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);

        $this->postJson('/api/v1/wallet/topup-intent', ['amount' => 50000, 'channel' => 'va'])
            ->assertCreated()
            ->assertJsonPath('payment.status', 'pending')
            ->assertJsonPath('payment.amount', 50000)
            ->assertJsonPath('payment.channel', 'va')
            ->assertJsonPath('payment.instructions.type', 'fake');

        $this->assertSame(1, Payment::where('user_id', $user->id)->where('status', 'pending')->count());
        $this->assertSame(0, app(WalletService::class)->balance($user));
    }

    public function test_topup_intent_needs_auth_and_valid_input(): void
    {
        $this->postJson('/api/v1/wallet/topup-intent', ['amount' => 50000])->assertUnauthorized();

        Sanctum::actingAs($this->warga());
        foreach ([0, 999, 1000001, 'abc', null] as $bad) {
            $this->postJson('/api/v1/wallet/topup-intent', ['amount' => $bad])->assertStatus(422);
        }
        $this->postJson('/api/v1/wallet/topup-intent', ['amount' => 5000, 'channel' => 'kartu'])->assertStatus(422);
        $this->assertSame(0, Payment::count());
    }

    public function test_gateway_failure_is_502_and_the_payment_is_marked_failed(): void
    {
        $this->app->bind(PaymentGateway::class, fn () => new class implements PaymentGateway
        {
            public function createCharge(string $reference, int $amount, string $channel): Charge
            {
                throw new RuntimeException('penyedia mati');
            }

            public function verifyWebhookSignature(string $rawBody, array $headers): bool
            {
                return false;
            }

            public function parseWebhook(string $rawBody): WebhookEvent
            {
                throw new RuntimeException('tidak dipakai');
            }
        });
        Sanctum::actingAs($this->warga());

        $this->postJson('/api/v1/wallet/topup-intent', ['amount' => 50000])->assertStatus(502)->assertJsonPath('error', 'payment_provider_error');
        $this->assertSame('failed', Payment::firstOrFail()->status);
    }

    public function test_signed_paid_webhook_credits_the_wallet_once_without_any_auth(): void
    {
        $user = $this->warga();
        $payment = $this->intent($user);
        $this->app['auth']->forgetGuards(); // webhook datang dari penyedia, bukan dari user

        $this->webhook($this->paid($payment))->assertOk()->assertJsonPath('result', 'credited');

        $this->assertSame(50000, app(WalletService::class)->balance($user));
        $this->assertSame('paid', $payment->fresh()->status);
        $this->assertNotNull($payment->fresh()->paid_at);
        $entry = WalletEntry::where('kind', 'topup')->firstOrFail();
        $this->assertSame(50000, $entry->amount);
        $this->assertSame('Payment', $entry->getRawOriginal('ref_type'));
        $this->assertSame((string) $payment->id, $entry->getRawOriginal('ref_id'));
    }

    public function test_the_same_webhook_twice_credits_once(): void
    {
        $user = $this->warga();
        $payment = $this->intent($user);
        $payload = $this->paid($payment);

        $this->webhook($payload)->assertOk()->assertJsonPath('result', 'credited');
        $this->webhook($payload)->assertOk()->assertJsonPath('result', 'duplicate');
        $this->webhook($this->paid($payment, 'evt-other-id'))->assertOk()->assertJsonPath('result', 'duplicate');

        $this->assertSame(50000, app(WalletService::class)->balance($user));
        $this->assertSame(1, WalletEntry::where('kind', 'topup')->count());
    }

    public function test_forged_or_missing_signature_is_rejected_and_credits_nothing(): void
    {
        $user = $this->warga();
        $payment = $this->intent($user);
        $payload = $this->paid($payment);

        $this->webhook($payload, 'ff'.str_repeat('0', 62))->assertUnauthorized()->assertJsonPath('error', 'invalid_signature');
        $this->webhook($payload, null)->assertUnauthorized();
        $this->webhook($payload, '')->assertUnauthorized();
        // Tanda tangan sah untuk isi lain tidak berlaku untuk isi ini.
        $other = (new FakePaymentGateway(self::SECRET))->sign('{"lain":1}');
        $this->webhook($payload, $other)->assertUnauthorized();
        // Isi diubah setelah ditandatangani (nominal digelembungkan).
        $signed = (new FakePaymentGateway(self::SECRET))->sign(json_encode($payload));
        $this->webhook($this->paid($payment, amount: 900000), $signed)->assertUnauthorized();

        $this->assertSame(0, app(WalletService::class)->balance($user));
        $this->assertSame('pending', $payment->fresh()->status);
        $this->assertSame(0, WalletEntry::where('kind', 'topup')->count());
    }

    public function test_without_a_configured_secret_every_webhook_is_rejected(): void
    {
        $payment = $this->intent($this->warga());
        config(['naura.payments.webhook_secret' => '']);

        // Penyerang yang menebak rahasia kosong tetap ditolak.
        $raw = json_encode($this->paid($payment));
        $this->webhook([], hash_hmac('sha256', $raw, ''), $raw)->assertUnauthorized();
        $this->webhook([], '', $raw)->assertUnauthorized();
        $this->assertSame('pending', $payment->fresh()->status);
    }

    public function test_signed_but_wrong_amount_is_rejected_and_credits_nothing(): void
    {
        $user = $this->warga();
        $payment = $this->intent($user);

        $this->webhook($this->paid($payment, amount: 99999))->assertStatus(422)->assertJsonPath('error', 'amount_mismatch');

        $this->assertSame(0, app(WalletService::class)->balance($user));
        $this->assertSame('pending', $payment->fresh()->status);
    }

    public function test_unknown_reference_and_garbage_payloads(): void
    {
        $this->webhook(['event_id' => 'e', 'reference' => 'NAURA-TIDAKADA', 'status' => 'paid', 'amount' => 1000])->assertNotFound();

        $this->webhook(['event_id' => 'e', 'reference' => 'x', 'status' => 'bayar', 'amount' => 1000])->assertStatus(422);
        $this->webhook([], 'sign', 'bukan json')->assertStatus(422);
        $this->webhook([], 'sign', '{"event_id":"e","reference":"x","status":"paid","amount":"1000"}')->assertStatus(422);
        $this->assertSame(0, WalletEntry::count());
    }

    public function test_failed_and_expired_close_a_pending_payment_but_never_a_paid_one(): void
    {
        $user = $this->warga();
        $a = $this->intent($user);
        $this->webhook($this->paid($a, 'e1', status: 'expired'))->assertOk()->assertJsonPath('result', 'updated');
        $this->assertSame('expired', $a->fresh()->status);
        $this->assertSame(0, app(WalletService::class)->balance($user));

        $b = $this->intent($user, 20000);
        $this->webhook($this->paid($b, 'e2'))->assertOk();
        $this->webhook($this->paid($b, 'e3', status: 'failed'))->assertOk()->assertJsonPath('result', 'ignored');
        $this->assertSame('paid', $b->fresh()->status);
        $this->assertSame(20000, app(WalletService::class)->balance($user));
    }

    public function test_the_simulated_local_topup_still_works(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);

        $this->postJson('/api/v1/wallet/topup', ['amount' => 50000])->assertOk()->assertJsonPath('balance', 50000);
    }

    public function test_the_fake_gateway_is_refused_in_production_and_unknown_providers_fail_closed(): void
    {
        $this->app->detectEnvironment(fn () => 'production');
        try {
            app(PaymentGateway::class);
            $this->fail('fake gateway tidak boleh jalan di produksi');
        } catch (RuntimeException $e) {
            $this->assertStringContainsString('belum tersedia', $e->getMessage());
        }

        $this->app->detectEnvironment(fn () => 'testing');
        config(['naura.payments.provider' => 'midtrans']);
        $this->expectException(RuntimeException::class);
        app(PaymentGateway::class);
    }
}
