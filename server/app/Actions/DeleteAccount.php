<?php

namespace App\Actions;

use App\Enums\UserRole;
use App\Exceptions\AccountDeletionBlocked;
use App\Models\OtpCode;
use App\Models\Participation;
use App\Models\User;
use App\Models\Wallet;
use Illuminate\Support\Facades\DB;

class DeleteAccount
{
    /**
     * Status partisipasi yang berarti uang atau pesanan masih berjalan.
     * Tambahkan status baru di sini saat alur antar/pelepasan dana (5.4) menambahkannya.
     */
    private const ACTIVE_STATUSES = ['held'];

    /**
     * Baris `users` TIDAK dihapus: ledger, dompet, dan partisipasi menunjuk ke baris itu, dan
     * riwayat keuangan harus tetap utuh. Yang dihapus adalah identitasnya: nama, nomor HP, RT,
     * token, kode OTP, sesi. Hanya menyentuh tabel yang ada hari ini; tabel baru yang memuat
     * data pribadi harus ditambahkan di sini oleh irisan yang membuatnya.
     *
     * @throws AccountDeletionBlocked
     */
    public function __invoke(User $user): void
    {
        DB::transaction(function () use ($user) {
            // Kunci user dan dompetnya, supaya join atau top-up bersamaan tidak menyelinap
            // di antara pengecekan dan penghapusan.
            $user = User::whereKey($user->id)->lockForUpdate()->firstOrFail();
            $wallet = Wallet::firstOrCreate(['user_id' => $user->id]);
            Wallet::whereKey($wallet->id)->lockForUpdate()->first();

            $active = Participation::where('user_id', $user->id)->whereIn('status', self::ACTIVE_STATUSES)->count();
            $balance = (int) $wallet->entries()->sum('amount');

            $reasons = array_values(array_filter([
                $active > 0 ? AccountDeletionBlocked::ACTIVE_PARTICIPATION : null,
                $balance > 0 ? AccountDeletionBlocked::WALLET_NOT_EMPTY : null,
            ]));
            if ($reasons !== []) {
                throw new AccountDeletionBlocked($reasons, $balance, $active);
            }

            $phone = $user->phone;

            $user->tokens()->delete();
            OtpCode::where('phone', $phone)->delete();
            DB::table('sessions')->where('user_id', $user->id)->delete();

            // Nomor HP pengganti tidak pernah lolos Phone::normalize, jadi tidak bisa dipakai masuk,
            // dan nomor asli bebas didaftarkan lagi. Peran diturunkan supaya baris ini tidak ikut
            // terpilih sebagai penjual/mitra oleh kueri berbasis peran.
            $user->forceFill([
                'phone' => 'deleted:'.$user->id,
                'name' => '',
                'rt_id' => null,
                'role' => UserRole::Warga,
                'phone_verified_at' => null,
                'deleted_at' => now(),
            ])->save();
        });
    }
}
