<?php

namespace App\Models;

use App\Enums\PaymentMethod;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable(['patungan_id', 'user_id', 'qty', 'amount', 'payment_method', 'status', 'idempotency_key'])]
class Participation extends Model
{
    /** Wallet: dana sudah didebit dan ditahan. */
    public const HELD = 'held';

    /** COD: belum ada uang berpindah; warga membayar tunai saat ambil. Dihitung ke batas COD sampai selesai. */
    public const PENDING_COD = 'pending_cod';

    /** Wallet yang batal: dana dikembalikan ke dompet. */
    public const REFUNDED = 'refunded';

    /** COD yang batal: tidak ada uang yang dikembalikan karena tidak pernah ada yang dipotong. */
    public const CANCELLED = 'cancelled';

    protected function casts(): array
    {
        return ['payment_method' => PaymentMethod::class];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function patungan(): BelongsTo
    {
        return $this->belongsTo(Patungan::class);
    }
}
