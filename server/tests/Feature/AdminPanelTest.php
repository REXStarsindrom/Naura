<?php

namespace Tests\Feature;

use App\Enums\UserRole;
use App\Filament\Auth\Login;
use App\Filament\Resources\Approvals\Pages\ListApprovals;
use App\Filament\Resources\Patungans\Pages\ListPatungans;
use App\Filament\Resources\Rts\Pages\CreateRt;
use App\Filament\Resources\Rts\Pages\ListRts;
use App\Filament\Resources\Users\Pages\ListUsers;
use App\Models\Approval;
use App\Models\AuditLog;
use App\Models\Patungan;
use App\Models\Rt;
use App\Models\User;
use Filament\Facades\Filament;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Livewire\Livewire;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class AdminPanelTest extends TestCase
{
    use MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        Filament::setCurrentPanel(Filament::getPanel('admin'));
    }

    private function admin(string $password = 'rahasia-banget'): User
    {
        return User::factory()->role(UserRole::Admin)->create(['password' => $password]);
    }

    // ---- admin:create ----

    public function test_admin_create_makes_a_hashed_password_admin_and_logs_it(): void
    {
        $this->artisan('admin:create', ['phone' => '0812-3456-7890', 'name' => 'Pak Ketua', '--password' => 'rahasia-banget'])
            ->assertSuccessful();

        $admin = User::where('phone', '+6281234567890')->firstOrFail();
        $this->assertSame(UserRole::Admin, $admin->role);
        $this->assertSame('Pak Ketua', $admin->name);
        $this->assertNotSame('rahasia-banget', $admin->password);
        $this->assertTrue(Hash::check('rahasia-banget', $admin->password));
        $this->assertSame('admin.created', AuditLog::first()->action);
    }

    public function test_admin_create_asks_for_the_password_and_promotes_an_existing_account(): void
    {
        $resident = $this->warga();

        $this->artisan('admin:create', ['phone' => $resident->phone, 'name' => 'Bu Ketua'])
            ->expectsQuestion('Kata sandi untuk panel admin (min. 8 karakter)', 'rahasia-banget')
            ->assertSuccessful();

        $this->assertSame(UserRole::Admin, $resident->fresh()->role);
        $this->assertSame(1, User::where('phone', $resident->phone)->count());
    }

    public function test_admin_create_rejects_a_bad_phone_or_short_password(): void
    {
        $this->artisan('admin:create', ['phone' => '12345', 'name' => 'X', '--password' => 'rahasia-banget'])->assertFailed();
        $this->artisan('admin:create', ['phone' => '081234567890', 'name' => 'X', '--password' => 'pendek'])->assertFailed();

        $this->assertSame(0, User::where('role', 'admin')->count());
    }

    // ---- akses panel ----

    public function test_guests_are_sent_to_the_login_page(): void
    {
        $this->get('/admin')->assertRedirect('/admin/login');
    }

    #[DataProvider('nonAdminRoles')]
    public function test_non_admin_roles_cannot_open_the_panel(UserRole $role): void
    {
        $this->actingAs(User::factory()->role($role)->create())->get('/admin')->assertForbidden();
    }

    /** @return array<string, array{UserRole}> */
    public static function nonAdminRoles(): array
    {
        return ['warga' => [UserRole::Warga], 'mitra' => [UserRole::MitraAntar], 'penjual' => [UserRole::Penjual]];
    }

    public function test_admins_can_open_the_panel(): void
    {
        $this->actingAs($this->admin());

        $this->get('/admin')->assertOk();
        $this->get('/admin/approvals')->assertOk();
    }

    public function test_login_uses_phone_and_password_and_refuses_non_admins(): void
    {
        $admin = $this->admin();
        $resident = User::factory()->create(['password' => 'rahasia-banget']);

        Livewire::test(Login::class)
            ->fillForm(['phone' => $resident->phone, 'password' => 'rahasia-banget'])
            ->call('authenticate')
            ->assertHasFormErrors(['phone']);
        $this->assertGuest();

        Livewire::test(Login::class)
            ->fillForm(['phone' => $admin->phone, 'password' => 'salah-banget'])
            ->call('authenticate')
            ->assertHasFormErrors(['phone']);
        $this->assertGuest();

        Livewire::test(Login::class)
            ->fillForm(['phone' => '0'.substr($admin->phone, 3), 'password' => 'rahasia-banget'])
            ->call('authenticate')
            ->assertHasNoFormErrors();
        $this->assertAuthenticatedAs($admin);
    }

    // ---- persetujuan lewat panel ----

    public function test_admin_approves_a_proposal_in_the_panel_and_it_executes_once(): void
    {
        $admin = $this->admin();
        $approval = Approval::create([
            'agent' => 'asisten', 'action_type' => 'close_patungan',
            'payload' => ['patungan_id' => 'gula-1'], 'status' => 'pending', 'assignee_id' => null,
        ]);

        $this->actingAs($admin);
        Livewire::test(ListApprovals::class)
            ->assertCanSeeTableRecords([$approval])
            ->callTableAction('approve', $approval)
            ->assertHasNoTableActionErrors()
            ->assertCanNotSeeTableRecords([$approval]); // filter bawaan hanya menampilkan yang menunggu

        $approval->refresh();
        $this->assertSame('executed', $approval->status->value);
        $this->assertSame($admin->id, $approval->decided_by);
        $this->assertSame('cancelled', Patungan::find('gula-1')->status->value);
        $this->assertSame(['approval.approved', 'approval.executed'], AuditLog::orderBy('id')->pluck('action')->all());
    }

    public function test_admin_rejects_a_proposal_in_the_panel_without_effect(): void
    {
        $this->actingAs($this->admin());
        $approval = Approval::create([
            'agent' => 'asisten', 'action_type' => 'close_patungan',
            'payload' => ['patungan_id' => 'gula-1'], 'status' => 'pending',
        ]);

        Livewire::test(ListApprovals::class)->callTableAction('reject', $approval);

        $this->assertSame('rejected', $approval->fresh()->status->value);
        $this->assertSame('open', Patungan::find('gula-1')->status->value);
    }

    public function test_the_panel_cannot_decide_an_already_decided_proposal(): void
    {
        $this->actingAs($this->admin());
        $approval = Approval::create([
            'agent' => 'asisten', 'action_type' => 'close_patungan',
            'payload' => ['patungan_id' => 'gula-1'], 'status' => 'rejected',
        ]);

        Livewire::test(ListApprovals::class)
            ->filterTable('status', 'rejected')
            ->assertTableActionHidden('approve', $approval)
            ->assertTableActionHidden('reject', $approval);
    }

    // ---- resource lain ----

    public function test_users_patungan_and_rt_resources_render_for_admin(): void
    {
        $this->actingAs($this->admin());

        Livewire::test(ListUsers::class)->assertSuccessful()->assertCanSeeTableRecords(User::all());
        Livewire::test(ListPatungans::class)->assertSuccessful()->assertCanSeeTableRecords(Patungan::all());
        Livewire::test(ListRts::class)->assertSuccessful()->assertCanSeeTableRecords(Rt::all());
    }

    public function test_admin_can_create_an_rt(): void
    {
        $this->actingAs($this->admin());

        Livewire::test(CreateRt::class)
            ->fillForm(['name' => 'RT 09 / RW 01', 'kelurahan' => 'Sukamaju', 'posko_name' => 'Pos Ronda', 'posko_lat' => -6.2, 'posko_lng' => 106.8])
            ->call('create')
            ->assertHasNoFormErrors();

        $this->assertDatabaseHas('rts', ['name' => 'RT 09 / RW 01', 'posko_name' => 'Pos Ronda']);
    }
}
