<?php

namespace App\Actions;

use App\Enums\PatunganStatus;
use App\Enums\PaymentMethod;
use App\Exceptions\CodNotAllowed;
use App\Exceptions\PatunganClosed;
use App\Exceptions\QuotaExceeded;
use App\Models\Participation;
use App\Models\Patungan;
use App\Models\User;
use App\Payments\CodPolicy;
use App\Services\WalletService;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;

class JoinPatungan
{
    public function __construct(
        private readonly WalletService $wallets,
        private readonly CodPolicy $cod,
    ) {}

    /**
     * Satu transaksi: kuota, catatan peserta, dan (khusus wallet) potongan dompet berhasil bersama
     * atau gagal bersama. Kunci idempotensi yang sama mengembalikan hasil yang sama
     * tanpa memotong dompet atau menghitung batas COD dua kali, apa pun metode yang dikirim ulang.
     *
     * @return array{0: Participation, 1: Patungan}
     */
    public function __invoke(
        User $user,
        string $patunganId,
        int $qty,
        string $key,
        PaymentMethod $method = PaymentMethod::Wallet,
    ): array {
        try {
            return DB::transaction(fn () => $this->run($user, $patunganId, $qty, $key, $method));
        } catch (UniqueConstraintViolationException) {
            // Dua request berkunci sama datang berbarengan; yang kalah memakai hasil yang menang.
            return $this->replay($user, $key);
        }
    }

    private function run(User $user, string $patunganId, int $qty, string $key, PaymentMethod $method): array
    {
        // Kunci baris user lebih dulu: dua join COD bersamaan oleh warga yang sama berurutan,
        // jadi hitungan batas COD tidak bisa dilewati lewat balapan. Dibaca ulang supaya blokir terbaru berlaku.
        $locked = $method === PaymentMethod::Cod
            ? User::whereKey($user->id)->lockForUpdate()->firstOrFail()
            : $user;

        if ($this->existing($user, $key) !== null) {
            return $this->replay($user, $key);
        }

        $patungan = Patungan::visibleTo($user)->find($patunganId)
            ?? throw (new ModelNotFoundException)->setModel(Patungan::class, [$patunganId]);

        $amount = $patungan->totalFor($qty);

        // Kuota dicek lebih dulu supaya Ibu tahu kuotanya habis sebelum disuruh mengisi saldo.
        // Saldo dicek oleh debit() di bawah (dengan kunci baris); kalau kurang, transaksi ini batal
        // dan kuota yang baru diambil ikut kembali. Batas COD sama: dilempar setelah tryJoin, dibatalkan bersama.
        if (! Patungan::tryJoin($patungan->id, $qty)) {
            $fresh = $patungan->fresh();
            throw $fresh->isJoinable()
                ? new QuotaExceeded($fresh->remaining())
                : new PatunganClosed;
        }

        if ($method === PaymentMethod::Cod) {
            $violation = $this->cod->violation($locked, $patungan, $amount);
            if ($violation !== null) {
                throw new CodNotAllowed($violation);
            }
        }

        $participation = Participation::create([
            'patungan_id' => $patungan->id,
            'user_id' => $user->id,
            'qty' => $qty,
            'amount' => $amount,
            'payment_method' => $method,
            'status' => $method === PaymentMethod::Cod ? Participation::PENDING_COD : Participation::HELD,
            'idempotency_key' => $key,
        ]);

        // COD tidak menyentuh dompet: uang berpindah tunai saat ambil.
        if ($method === PaymentMethod::Wallet) {
            $this->wallets->debit($user, $amount, 'join', $participation);
        }

        $fresh = $patungan->fresh();
        if ($fresh->remaining() === 0) {
            Patungan::whereKey($fresh->id)
                ->where('status', PatunganStatus::Open->value)
                ->update(['status' => PatunganStatus::Fulfilled->value]);
            $fresh = $fresh->fresh();
        }

        return [$participation, $fresh];
    }

    private function existing(User $user, string $key): ?Participation
    {
        return Participation::where('user_id', $user->id)->where('idempotency_key', $key)->first();
    }

    private function replay(User $user, string $key): array
    {
        $existing = $this->existing($user, $key) ?? throw new \LogicException('participation hilang');

        return [$existing, $existing->patungan];
    }
}
