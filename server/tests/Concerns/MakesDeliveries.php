<?php

namespace Tests\Concerns;

use App\Actions\CreateDelivery;
use App\Enums\Fulfillment;
use App\Enums\PaymentMethod;
use App\Enums\UserRole;
use App\Models\Delivery;
use App\Models\DriverProfile;
use App\Models\Participation;
use App\Models\Patungan;
use App\Models\User;
use Illuminate\Http\UploadedFile;

/** Bahan test pengantaran. Butuh MakesUsers (seedData, warga). */
trait MakesDeliveries
{
    /** Mitra antar. verified=false: baru mendaftar (peran masih warga, profil belum diverifikasi). */
    protected function driver(bool $verified = true, bool $online = true): User
    {
        $user = User::factory()->create(['rt_id' => $this->rtId(), 'role' => $verified ? UserRole::MitraAntar : UserRole::Warga]);
        DriverProfile::create(['user_id' => $user->id, 'vehicle' => 'Honda Beat', 'plate' => 'D 1234 ABC', 'ktp_path' => 'ktp/x.jpg'])
            ->forceFill(['verified_at' => $verified ? now() : null, 'is_online' => $online])->save();

        return $user;
    }

    protected function wargaWithAddress(float $lat = -6.9350, float $lng = 107.6040, string $text = 'Jl. Tegallega No. 1'): User
    {
        $user = $this->warga();
        $user->forceFill(['address_lat' => $lat, 'address_lng' => $lng, 'address_text' => $text])->save();

        return $user;
    }

    protected function fulfilled(string $id = 'gula-1'): Patungan
    {
        $patungan = Patungan::findOrFail($id);
        $patungan->update(['status' => 'fulfilled', 'collected_qty' => $patungan->target_qty]);

        return $patungan->fresh();
    }

    protected function participate(Patungan $patungan, User $user, int $qty = 1, PaymentMethod $method = PaymentMethod::Wallet): Participation
    {
        return Participation::create([
            'patungan_id' => $patungan->id,
            'user_id' => $user->id,
            'qty' => $qty,
            'amount' => $qty * $patungan->group_price,
            'payment_method' => $method,
            'status' => $method === PaymentMethod::Cod ? Participation::PENDING_COD : Participation::HELD,
            'idempotency_key' => 'key-'.bin2hex(random_bytes(6)),
        ]);
    }

    /** Delivery rumah dengan satu titik per warga (masing-masing beralamat). */
    protected function houseDelivery(int $residents = 2, string $id = 'gula-1'): array
    {
        $patungan = $this->fulfilled($id);
        $users = [];
        for ($i = 0; $i < $residents; $i++) {
            $user = $this->wargaWithAddress(-6.9350 + $i * 0.002, 107.6040 + $i * 0.002, 'Rumah '.($i + 1));
            $this->participate($patungan, $user);
            $users[] = $user;
        }

        return [app(CreateDelivery::class)($patungan, Fulfillment::Rumah), $users];
    }

    protected function poskoDelivery(string $id = 'gula-1', ?User $opener = null): array
    {
        $patungan = $this->fulfilled($id);
        $opener ??= $this->warga();
        $patungan->forceFill(['opener_id' => $opener->id])->save();
        $this->participate($patungan, $opener);

        return [app(CreateDelivery::class)($patungan->fresh()), $opener];
    }

    protected function photo(string $name = 'bukti.jpg'): UploadedFile
    {
        return UploadedFile::fake()->image($name, 200, 200);
    }

    /** Majukan job sampai driver membawa barang (accepted -> picked_up). */
    protected function pickedUp(Delivery $delivery, User $driver): Delivery
    {
        $delivery->forceFill(['driver_id' => $driver->id, 'status' => 'picked_up', 'assigned_at' => now(), 'picked_up_at' => now()])->save();

        return $delivery->fresh();
    }
}
