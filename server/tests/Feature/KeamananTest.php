<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Route;
use Laravel\Sanctum\Sanctum;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class KeamananTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
    }

    private function config(): array
    {
        return require config_path('cors.php');
    }

    // ---- CORS ----

    public function test_cors_allows_no_origin_by_default(): void
    {
        $this->assertSame([], config('cors.allowed_origins'));
        $this->assertNotContains('*', config('cors.allowed_origins'));
        $this->assertFalse(config('cors.supports_credentials'));

        $this->options('/api/v1/me', [], $this->preflight('https://evil.example'))
            ->assertHeaderMissing('Access-Control-Allow-Origin');
        $this->getJson('/api/v1/rts', ['Origin' => 'https://evil.example'])
            ->assertHeaderMissing('Access-Control-Allow-Origin');
    }

    public function test_cors_allows_only_the_configured_origins(): void
    {
        // Dua asal: dengan satu asal saja pustaka CORS selalu menjawab asal itu (aman: browser asal lain menolaknya).
        config(['cors.allowed_origins' => ['https://admin.naura.test', 'https://app.naura.test']]);

        $this->options('/api/v1/me', [], $this->preflight('https://admin.naura.test'))
            ->assertHeader('Access-Control-Allow-Origin', 'https://admin.naura.test');
        $this->options('/api/v1/me', [], $this->preflight('https://evil.example'))
            ->assertHeaderMissing('Access-Control-Allow-Origin');

        Sanctum::actingAs($this->warga());
        $this->getJson('/api/v1/me', ['Origin' => 'https://admin.naura.test'])
            ->assertOk()
            ->assertHeader('Access-Control-Allow-Origin', 'https://admin.naura.test');
        $this->getJson('/api/v1/me', ['Origin' => 'https://evil.example'])
            ->assertHeaderMissing('Access-Control-Allow-Origin');
    }

    public function test_a_single_allowed_origin_is_never_echoed_for_another_origin(): void
    {
        config(['cors.allowed_origins' => ['https://admin.naura.test']]);

        $header = $this->options('/api/v1/me', [], $this->preflight('https://evil.example'))->headers->get('Access-Control-Allow-Origin');

        $this->assertNotSame('https://evil.example', $header);
        $this->assertNotSame('*', $header);
    }

    public function test_cors_only_covers_the_api_and_the_headers_the_app_sends(): void
    {
        config(['cors.allowed_origins' => ['https://admin.naura.test']]);

        $this->get('/kebijakan-privasi', ['Origin' => 'https://admin.naura.test'])
            ->assertHeaderMissing('Access-Control-Allow-Origin');

        $allowed = $this->options('/api/v1/patungan/gula-1/join', [], $this->preflight('https://admin.naura.test', 'POST', 'authorization,content-type,idempotency-key'))
            ->assertHeader('Access-Control-Allow-Origin', 'https://admin.naura.test')
            ->headers->get('Access-Control-Allow-Headers');
        $this->assertStringContainsStringIgnoringCase('idempotency-key', (string) $allowed);
        $this->assertStringNotContainsString('*', (string) $allowed);
    }

    public function test_cors_origins_come_from_a_comma_separated_env(): void
    {
        $this->assertSame(
            ['https://a.test', 'https://b.test'],
            $this->withEnv('CORS_ALLOWED_ORIGINS', ' https://a.test, ,https://b.test ', fn () => $this->config()['allowed_origins']),
        );
        $this->assertSame([], $this->withEnv('CORS_ALLOWED_ORIGINS', '', fn () => $this->config()['allowed_origins']));
    }

    // ---- Header keamanan ----

    public function test_every_kind_of_response_carries_the_security_headers(): void
    {
        $user = $this->warga();
        Sanctum::actingAs($user);

        foreach ([
            $this->getJson('/api/v1/me'),
            $this->getJson('/api/v1/nope'),
            $this->patchJson('/api/v1/me', ['name' => 'A']),
            $this->get('/kebijakan-privasi'),
            $this->get('/up'),
            $this->get('/tidak-ada'),
        ] as $response) {
            $response
                ->assertHeader('X-Content-Type-Options', 'nosniff')
                ->assertHeader('Referrer-Policy', 'no-referrer')
                ->assertHeader('X-Frame-Options', 'DENY');
            $this->assertStringContainsString("frame-ancestors 'none'", $response->headers->get('Content-Security-Policy'));
            $this->assertStringContainsString("default-src 'none'", $response->headers->get('Content-Security-Policy'));
        }
    }

    public function test_unauthenticated_and_preflight_responses_are_marked_too(): void
    {
        $this->getJson('/api/v1/me')->assertUnauthorized()->assertHeader('X-Content-Type-Options', 'nosniff');
        $this->options('/api/v1/me', [], $this->preflight('https://evil.example'))
            ->assertHeader('X-Content-Type-Options', 'nosniff');
    }

    public function test_hsts_is_only_sent_in_production(): void
    {
        $this->get('/up')->assertHeaderMissing('Strict-Transport-Security');
        $this->getJson('/api/v1/me')->assertHeaderMissing('Strict-Transport-Security');

        $this->app->detectEnvironment(fn () => 'production');

        $this->get('/up')->assertHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
        $this->getJson('/api/v1/me')->assertHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
        $this->get('/kebijakan-privasi')->assertHeader('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
    }

    public function test_a_header_set_by_the_route_is_not_overwritten(): void
    {
        Route::get('/_uji-header', fn () => response('x', 200, ['X-Frame-Options' => 'SAMEORIGIN']));

        $this->get('/_uji-header')->assertHeader('X-Frame-Options', 'SAMEORIGIN')->assertHeader('X-Content-Type-Options', 'nosniff');
    }

    // ---- Halaman publik ----

    public function test_health_check_is_still_up(): void
    {
        $this->get('/up')->assertOk();
    }

    public function test_privacy_page_is_public_html_without_cookies(): void
    {
        $response = $this->get('/kebijakan-privasi')->assertOk();

        $this->assertStringContainsString('text/html', $response->headers->get('Content-Type'));
        $this->assertSame([], $response->headers->getCookies(), 'halaman publik tidak boleh memasang cookie');
        $response->assertSee('<html lang="id">', false);
    }

    public function test_privacy_page_is_honest_about_data_and_deletion(): void
    {
        $page = $this->get('/kebijakan-privasi')->assertOk();

        foreach (['Nomor HP', 'Nama', 'RT', 'Koordinat alamat rumah', 'Riwayat patungan', 'Dompet', 'Hapus akun', 'saldo dompet sudah nol', 'tanpa identitas Anda'] as $text) {
            $page->assertSee($text, false);
        }
        // Kontak resmi belum ada: harus tetap terlihat sebagai tempat kosong, bukan dikarang.
        $page->assertSee('[ISI KONTAK RESMI]', false);
        $this->assertSame(1, substr_count($page->getContent(), '[ISI KONTAK RESMI]'));
        $page->assertSee('id="hapus-akun"', false);
    }

    public function test_privacy_page_makes_no_compliance_or_certification_claims_and_no_em_dash(): void
    {
        $text = mb_strtolower($this->get('/kebijakan-privasi')->getContent());

        foreach (['gdpr', 'iso 27001', 'iso27001', 'sertifikat', 'tersertifikasi', 'bersertifikat', 'sesuai uu', 'sesuai undang', 'pci', 'soc 2', 'jaminan', 'dijamin', '100% aman', 'sepenuhnya aman', '—'] as $claim) {
            $this->assertStringNotContainsString($claim, $text, "klaim yang tidak kita punya: {$claim}");
        }
    }

    private function preflight(string $origin, string $method = 'GET', string $headers = 'authorization'): array
    {
        return [
            'Origin' => $origin,
            'Access-Control-Request-Method' => $method,
            'Access-Control-Request-Headers' => $headers,
        ];
    }

    private function withEnv(string $key, string $value, callable $fn): mixed
    {
        $env = $_ENV;
        $server = $_SERVER;
        $put = getenv($key);
        $_ENV[$key] = $_SERVER[$key] = $value;
        putenv("{$key}={$value}");

        try {
            return $fn();
        } finally {
            $_ENV = $env;
            $_SERVER = $server;
            $put === false ? putenv($key) : putenv("{$key}={$put}");
        }
    }
}
