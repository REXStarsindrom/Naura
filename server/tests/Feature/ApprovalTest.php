<?php

namespace Tests\Feature;

use App\Actions\CreateDelivery;
use App\Approvals\ActionFailed;
use App\Approvals\ActionHandler;
use App\Approvals\ActionRegistry;
use App\Approvals\Handlers\CreateDeliveryHandler;
use App\Approvals\Handlers\SetPriceHandler;
use App\Enums\UserRole;
use App\Jobs\ExecuteApproval;
use App\Models\Approval;
use App\Models\AuditLog;
use App\Models\Delivery;
use App\Models\Participation;
use App\Models\Patungan;
use App\Models\User;
use App\Services\WalletService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Queue;
use Illuminate\Testing\TestResponse;
use Illuminate\Validation\ValidationException;
use InvalidArgumentException;
use Laravel\Sanctum\Sanctum;
use RuntimeException;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class ApprovalTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        FakeDeliveryAction::$calls = [];
    }

    private function propose(string $type, array $payload, ?User $assignee): Approval
    {
        return app(ActionRegistry::class)->propose('asisten', $type, $payload, $assignee);
    }

    private function decide(User $as, Approval $approval, string $decision = 'approve'): TestResponse
    {
        Sanctum::actingAs($as);

        return $this->postJson("/api/v1/approvals/{$approval->id}/decide", ['decision' => $decision]);
    }

    private function admin(): User
    {
        return User::factory()->role(UserRole::Admin)->create();
    }

    private function join(User $user, string $id, int $qty, string $key): void
    {
        Sanctum::actingAs($user);
        $this->postJson("/api/v1/patungan/{$id}/join", ['qty' => $qty], ['Idempotency-Key' => $key])->assertOk();
    }

    private function fakeDeliveryAction(): void
    {
        $this->app->bind(CreateDelivery::class, fn () => new FakeDeliveryAction);
    }

    // ---- setuju = aksi jalan tepat sekali ----

    public function test_approving_close_patungan_closes_it_and_refunds_exactly_once(): void
    {
        $resident = $this->warga(100000);
        $this->join($resident, 'gula-1', 2, 'a-key-000001'); // 8 + 2 dari 15, belum penuh
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval)
            ->assertOk()
            ->assertJsonPath('status', 'executed')
            ->assertJsonPath('error', null);

        $this->assertSame('cancelled', Patungan::find('gula-1')->status->value);
        $this->assertSame(100000, app(WalletService::class)->balance($resident));
        $this->assertSame('refunded', Participation::where('user_id', $resident->id)->value('status'));

        $approval->refresh();
        $this->assertSame($resident->id, $approval->decided_by);
        $this->assertNotNull($approval->decided_at);
        $this->assertNotNull($approval->executed_at);
        $this->assertSame(['patungan_id' => 'gula-1', 'status' => 'cancelled'], $approval->result);
    }

    public function test_close_patungan_on_a_full_batch_fulfils_it(): void
    {
        $resident = $this->warga();
        Patungan::whereKey('gula-1')->update(['collected_qty' => 15]); // penuh tapi status masih open
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'executed');

        $this->assertSame('fulfilled', Patungan::find('gula-1')->status->value);
    }

    public function test_approval_is_written_to_the_audit_log(): void
    {
        $resident = $this->warga();
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval)->assertOk();

        $logs = AuditLog::where('subject_type', 'Approval')->where('subject_id', (string) $approval->id)->orderBy('id')->get();
        $this->assertSame(['approval.approved', 'approval.executed'], $logs->pluck('action')->all());
        $this->assertSame($resident->id, $logs[0]->actor_id);
        $this->assertSame('close_patungan', $logs[0]->meta['action_type']);
        $this->assertNull($logs[1]->actor_id); // dijalankan sistem atas nama penyetuju
        $this->assertSame($resident->id, $logs[1]->meta['decided_by']);
    }

    public function test_the_action_is_not_run_by_the_request_but_by_the_job(): void
    {
        $this->fakeDeliveryAction();
        Patungan::whereKey('gula-1')->update(['status' => 'fulfilled']);
        $resident = $this->warga();
        $approval = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident);

        Queue::fake();
        $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'approved');

        Queue::assertPushed(ExecuteApproval::class, fn (ExecuteApproval $j) => $j->approvalId === $approval->id);
        $this->assertSame([], FakeDeliveryAction::$calls, 'request tidak boleh menjalankan aksinya sendiri');
    }

    // ---- tolak = tidak ada efek ----

    public function test_rejecting_has_no_effect_and_never_runs_the_job(): void
    {
        Queue::fake();
        $resident = $this->warga();
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval, 'reject')->assertOk()->assertJsonPath('status', 'rejected');

        Queue::assertNothingPushed();
        $this->assertSame('open', Patungan::find('gula-1')->status->value);
        $approval->refresh();
        $this->assertSame($resident->id, $approval->decided_by);
        $this->assertNull($approval->executed_at);
        $this->assertSame(['approval.rejected'], AuditLog::pluck('action')->all());
    }

    public function test_the_job_never_runs_an_approval_that_was_not_approved(): void
    {
        $this->fakeDeliveryAction();
        Patungan::whereKey('gula-1')->update(['status' => 'fulfilled']);
        $resident = $this->warga();
        $pending = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident);
        $rejected = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident);
        $this->decide($resident, $rejected, 'reject')->assertOk();

        ExecuteApproval::dispatchSync($pending->id);
        ExecuteApproval::dispatchSync($rejected->id);

        $this->assertSame([], FakeDeliveryAction::$calls);
        $this->assertSame('pending', $pending->fresh()->status->value);
        $this->assertSame('rejected', $rejected->fresh()->status->value);
    }

    // ---- peran dan penerima ----

    public function test_only_the_assignee_or_an_admin_may_decide(): void
    {
        $assignee = $this->warga();
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $assignee);

        $others = [
            $this->warga(),
            User::factory()->role(UserRole::MitraAntar)->create(),
            User::factory()->role(UserRole::Penjual)->create(),
        ];
        foreach ($others as $other) {
            $this->decide($other, $approval)->assertForbidden();
            $this->decide($other, $approval, 'reject')->assertForbidden();
        }

        $this->assertSame('pending', $approval->fresh()->status->value);
        $this->assertSame('open', Patungan::find('gula-1')->status->value);
        $this->assertSame(0, AuditLog::count());
    }

    public function test_an_approval_without_an_assignee_belongs_to_admins_only(): void
    {
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], null);

        $this->decide($this->warga(), $approval)->assertForbidden();
        $this->decide($this->admin(), $approval)->assertOk()->assertJsonPath('status', 'executed');
    }

    public function test_an_admin_may_decide_an_approval_assigned_to_a_resident(): void
    {
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $this->warga());
        $admin = $this->admin();

        $this->decide($admin, $approval)->assertOk();

        $this->assertSame($admin->id, $approval->fresh()->decided_by);
    }

    public function test_decide_requires_a_token_and_a_valid_decision(): void
    {
        $resident = $this->warga();
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $resident);

        $this->postJson("/api/v1/approvals/{$approval->id}/decide", ['decision' => 'approve'])->assertUnauthorized();

        $this->decide($resident, $approval, 'mungkin')->assertStatus(422);
        $this->decide($resident, new Approval(['id' => 9999]))->assertNotFound();
        $this->assertSame('pending', $approval->fresh()->status->value);
    }

    // ---- keputusan ganda ----

    public function test_deciding_twice_is_a_409_and_the_action_runs_once(): void
    {
        $this->fakeDeliveryAction();
        Patungan::whereKey('gula-1')->update(['status' => 'fulfilled']);
        $resident = $this->warga();
        $approval = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval)->assertOk();
        $this->decide($resident, $approval)->assertStatus(409)->assertJsonPath('error', 'already_decided')->assertJsonPath('status', 'executed');
        $this->decide($resident, $approval, 'reject')->assertStatus(409);
        $this->decide($this->admin(), $approval)->assertStatus(409);

        $this->assertCount(1, FakeDeliveryAction::$calls);
        $this->assertSame(['approval.approved', 'approval.executed'], AuditLog::orderBy('id')->pluck('action')->all());
    }

    public function test_rerunning_the_job_does_not_run_the_action_again(): void
    {
        $this->fakeDeliveryAction();
        Patungan::whereKey('gula-1')->update(['status' => 'fulfilled']);
        $resident = $this->warga();
        $approval = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident);
        $this->decide($resident, $approval)->assertOk();

        ExecuteApproval::dispatchSync($approval->id);
        ExecuteApproval::dispatchSync($approval->id);

        $this->assertCount(1, FakeDeliveryAction::$calls);
        $this->assertSame(1, AuditLog::where('action', 'approval.executed')->count());
    }

    public function test_rejecting_an_approved_approval_is_a_409(): void
    {
        $resident = $this->warga();
        $approval = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $resident);
        $this->decide($resident, $approval)->assertOk();

        $this->decide($resident, $approval, 'reject')->assertStatus(409);

        $this->assertSame('executed', $approval->fresh()->status->value);
    }

    // ---- create_delivery ----

    public function test_create_delivery_calls_the_delivery_action_with_the_patungan(): void
    {
        $this->fakeDeliveryAction();
        Patungan::whereKey('gula-1')->update(['status' => 'fulfilled']);
        $resident = $this->warga();
        $approval = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'executed');

        $this->assertSame(['gula-1'], FakeDeliveryAction::$calls);
    }

    public function test_create_delivery_runs_the_real_delivery_action_once(): void
    {
        $buyer = $this->warga(300000);
        $this->join($buyer, 'gula-1', 7, 'a-key-000001'); // 8 + 7 = 15: penuh, jadi fulfilled
        $approval = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $this->warga());

        $this->decide($approval->assignee, $approval)->assertOk()->assertJsonPath('status', 'executed');
        $this->decide($approval->assignee, $approval)->assertStatus(409);

        $delivery = Delivery::where('patungan_id', 'gula-1')->sole();
        $this->assertSame(['delivery_id' => $delivery->id], $approval->fresh()->result);
    }

    public function test_create_delivery_without_the_delivery_class_fails_with_a_clear_message_instead_of_crashing(): void
    {
        $this->app->bind(CreateDeliveryHandler::class, fn () => new CreateDeliveryHandler('App\Actions\KelasYangBelumAda'));
        Patungan::whereKey('gula-1')->update(['status' => 'fulfilled']);
        $resident = $this->warga();
        $approval = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval)
            ->assertOk()
            ->assertJsonPath('status', 'failed')
            ->assertJsonPath('error', 'Fitur pengantaran belum tersedia di server ini, usulan tidak dijalankan.');

        $this->assertNull($approval->fresh()->executed_at);
        $this->assertSame('approval.failed', AuditLog::orderByDesc('id')->value('action'));
    }

    public function test_create_delivery_only_for_a_fulfilled_patungan(): void
    {
        $this->fakeDeliveryAction();
        $resident = $this->warga();
        $approval = $this->propose('create_delivery', ['patungan_id' => 'gula-1'], $resident); // masih open

        $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'failed');

        $this->assertSame([], FakeDeliveryAction::$calls);
    }

    // ---- set_price ----

    public function test_set_price_changes_future_joins_but_not_what_earlier_participants_paid(): void
    {
        $early = $this->warga(100000);
        $late = $this->warga(100000);
        $this->join($early, 'gula-1', 2, 'a-key-000001'); // 2 x 15.500
        $resident = $this->warga();
        $approval = $this->propose('set_price', ['patungan_id' => 'gula-1', 'new_price' => 14000], $resident);

        $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'executed');

        $this->assertSame(14000, Patungan::find('gula-1')->group_price);
        $this->assertSame(31000, Participation::where('user_id', $early->id)->value('amount'));
        $this->assertSame(['patungan_id' => 'gula-1', 'old_price' => 15500, 'new_price' => 14000], $approval->fresh()->result);

        $this->join($late, 'gula-1', 2, 'b-key-000001');
        $this->assertSame(28000, Participation::where('user_id', $late->id)->value('amount'));

        // Dibatalkan: peserta awal dikembalikan sebesar yang dulu ia bayar, bukan harga baru.
        $this->travel(4)->days();
        $this->artisan('patungan:close-expired')->assertSuccessful();
        $this->assertSame(100000, app(WalletService::class)->balance($early));
    }

    public function test_set_price_rejects_prices_outside_zero_and_normal_price(): void
    {
        $resident = $this->warga();

        foreach ([17500, 20000] as $bad) { // harga normal gula-1 = 17.500
            $approval = $this->propose('set_price', ['patungan_id' => 'gula-1', 'new_price' => $bad], $resident);
            $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'failed');
        }

        $this->assertSame(15500, Patungan::find('gula-1')->group_price);
        $this->assertStringContainsString('Rp17.500', Approval::orderByDesc('id')->value('error'));
    }

    public function test_set_price_only_while_the_patungan_is_open(): void
    {
        Patungan::whereKey('gula-1')->update(['status' => 'fulfilled']);
        $resident = $this->warga();
        $approval = $this->propose('set_price', ['patungan_id' => 'gula-1', 'new_price' => 14000], $resident);

        $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'failed');

        $this->assertSame(15500, Patungan::find('gula-1')->group_price);
    }

    // ---- kegagalan ----

    public function test_a_failing_action_rolls_back_everything_it_changed(): void
    {
        $this->app->bind(SetPriceHandler::class, fn () => new class implements ActionHandler
        {
            public function rules(): array
            {
                return ['patungan_id' => ['required']];
            }

            public function describe(array $payload): array
            {
                return ['title' => 't', 'summary' => 's'];
            }

            public function execute(array $payload): array
            {
                Patungan::whereKey('gula-1')->update(['group_price' => 1]);
                throw new ActionFailed('Gagal di tengah jalan.');
            }
        });
        $resident = $this->warga();
        $approval = $this->propose('set_price', ['patungan_id' => 'gula-1'], $resident);

        $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'failed')->assertJsonPath('error', 'Gagal di tengah jalan.');

        $this->assertSame(15500, Patungan::find('gula-1')->group_price);
    }

    public function test_an_unexpected_error_marks_the_approval_failed_without_leaking_internals(): void
    {
        $this->app->bind(SetPriceHandler::class, fn () => new class implements ActionHandler
        {
            public function rules(): array
            {
                return ['patungan_id' => ['required']];
            }

            public function describe(array $payload): array
            {
                return ['title' => 't', 'summary' => 's'];
            }

            public function execute(array $payload): array
            {
                throw new RuntimeException('SQLSTATE rahasia');
            }
        });
        $resident = $this->warga();
        $approval = $this->propose('set_price', ['patungan_id' => 'gula-1'], $resident);

        $response = $this->decide($resident, $approval)->assertOk()->assertJsonPath('status', 'failed');

        $this->assertStringNotContainsString('rahasia', $response->getContent());
        $this->assertSame('SQLSTATE rahasia', AuditLog::where('action', 'approval.failed')->first()->meta['error']);
    }

    // ---- GET /approvals ----

    public function test_a_resident_only_sees_approvals_assigned_to_them(): void
    {
        $me = $this->warga();
        $neighbour = $this->warga();
        $mine = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $me);
        $this->propose('close_patungan', ['patungan_id' => 'beras-1'], $neighbour);
        $this->propose('close_patungan', ['patungan_id' => 'telur-1'], null);

        Sanctum::actingAs($me);
        $this->getJson('/api/v1/approvals')
            ->assertOk()
            ->assertJsonCount(1)
            ->assertJsonPath('0.id', $mine->id)
            ->assertJsonPath('0.status', 'pending')
            ->assertJsonPath('0.action_type', 'close_patungan')
            ->assertJsonPath('0.agent', 'asisten')
            ->assertJsonPath('0.title', 'Tutup patungan Gula Pasir')
            ->assertJsonPath('0.assignee.id', $me->id);
    }

    public function test_an_admin_sees_every_approval_and_pending_ones_come_first(): void
    {
        $resident = $this->warga();
        $first = $this->propose('close_patungan', ['patungan_id' => 'gula-1'], $resident);
        $second = $this->propose('close_patungan', ['patungan_id' => 'beras-1'], null);
        $third = $this->propose('close_patungan', ['patungan_id' => 'telur-1'], $this->warga());
        $this->decide($resident, $first, 'reject')->assertOk();

        Sanctum::actingAs($this->admin());
        $this->getJson('/api/v1/approvals')
            ->assertOk()
            ->assertJsonPath('*.id', [$third->id, $second->id, $first->id]);
        $this->getJson('/api/v1/approvals?status=rejected')->assertOk()->assertJsonPath('*.id', [$first->id]);
        $this->getJson('/api/v1/approvals?status=ngawur')->assertStatus(422);
    }

    public function test_listing_requires_a_token_and_describes_actions_in_plain_language(): void
    {
        $this->getJson('/api/v1/approvals')->assertUnauthorized();

        $resident = $this->warga();
        $this->propose('set_price', ['patungan_id' => 'gula-1', 'new_price' => 14000], $resident);

        Sanctum::actingAs($resident);
        $summary = $this->getJson('/api/v1/approvals')->assertOk()->json('0.summary');
        $this->assertStringContainsString('dari Rp15.500 menjadi Rp14.000 per kg', $summary);
        $this->assertStringContainsString('tetap memakai harga lama', $summary);
    }

    // ---- registri ----

    public function test_propose_validates_the_payload_and_runs_nothing(): void
    {
        $registry = app(ActionRegistry::class);

        try {
            $registry->propose('asisten', 'set_price', ['patungan_id' => 'gula-1', 'new_price' => 0], null);
            $this->fail('payload tidak sah harus ditolak');
        } catch (ValidationException) {
        }
        try {
            $registry->propose('asisten', 'close_patungan', ['patungan_id' => 'tidak-ada'], null);
            $this->fail('patungan tidak ada harus ditolak');
        } catch (ValidationException) {
        }
        $this->expectException(InvalidArgumentException::class);
        try {
            $registry->propose('asisten', 'hapus_semua', [], null);
        } finally {
            $this->assertSame(0, Approval::count());
            $this->assertSame('open', Patungan::find('gula-1')->status->value);
        }
    }
}

/** Pengganti App\Actions\CreateDelivery (dikerjakan irisan lain): hanya mencatat panggilannya. */
class FakeDeliveryAction
{
    /** @var list<string> */
    public static array $calls = [];

    public function __invoke(Patungan $patungan): void
    {
        self::$calls[] = $patungan->id;
    }
}
