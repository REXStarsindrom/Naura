<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use LogicException;

/** Ledger driver. Baris tidak pernah diubah atau dihapus; koreksi = baris baru berlawanan. */
#[Fillable(['driver_id', 'kind', 'amount', 'ref_type', 'ref_id', 'created_at'])]
class DriverEntry extends Model
{
    public const JOB_FEE = 'job_fee';

    public const COD_COLLECTED = 'cod_collected';

    public const REMITTANCE = 'remittance';

    public $timestamps = false;

    protected $hidden = ['driver_id'];

    protected static function booted(): void
    {
        static::updating(fn () => throw new LogicException('driver_entries hanya boleh ditambah.'));
        static::deleting(fn () => throw new LogicException('driver_entries hanya boleh ditambah.'));
    }

    protected function casts(): array
    {
        return ['created_at' => 'datetime', 'amount' => 'integer'];
    }

    /** Idempoten: kejadian yang sama (jenis + acuan) hanya tercatat satu kali. */
    public static function record(int $driverId, string $kind, int $amount, Model $ref): self
    {
        return static::firstOrCreate(
            ['kind' => $kind, 'ref_type' => class_basename($ref), 'ref_id' => (string) $ref->getKey()],
            ['driver_id' => $driverId, 'amount' => $amount, 'created_at' => now()],
        );
    }

    public static function sum(int $driverId, string ...$kinds): int
    {
        return (int) static::where('driver_id', $driverId)->whereIn('kind', $kinds)->sum('amount');
    }

    /** Tunai yang diterima dari warga dan belum disetor ke admin. */
    public static function cashOwed(int $driverId): int
    {
        return static::sum($driverId, self::COD_COLLECTED, self::REMITTANCE);
    }
}
