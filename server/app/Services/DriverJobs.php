<?php

namespace App\Services;

use App\Enums\DeliveryStatus;
use App\Enums\StopStatus;
use App\Exceptions\DeliveryError;
use App\Models\Delivery;
use App\Models\DeliveryStop;
use App\Models\DriverEntry;
use App\Models\DriverProfile;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;

/**
 * Alur kerja driver atas satu job. Setiap perpindahan status adalah satu UPDATE bersyarat
 * (WHERE status = yang kita lihat), jadi permintaan berulang atau berbarengan tidak melompat
 * dan tidak menggandakan uang.
 */
class DriverJobs
{
    public function __construct(private readonly PrivateFileStore $files) {}

    /** Accept ATOMIK: hanya satu driver yang menang (UPDATE ... WHERE driver_id IS NULL). */
    public function accept(User $driver, int $deliveryId): Delivery
    {
        return DB::transaction(function () use ($driver, $deliveryId) {
            // Kunci baris profil: dua accept dari driver yang sama tidak bisa sama-sama lolos cek "sedang antar".
            $profile = DriverProfile::where('user_id', $driver->id)->lockForUpdate()->firstOrFail();
            if (! $profile->is_online) {
                throw new DeliveryError('not_online', 409);
            }
            if (Delivery::where('driver_id', $driver->id)->whereIn('status', [DeliveryStatus::Accepted->value, DeliveryStatus::PickedUp->value])->exists()) {
                throw new DeliveryError('already_has_active_job', 409);
            }

            $took = Delivery::whereKey($deliveryId)
                ->where('status', DeliveryStatus::Pending->value)
                ->whereNull('driver_id')
                ->update(['status' => DeliveryStatus::Accepted->value, 'driver_id' => $driver->id, 'assigned_at' => now()]);

            if ($took !== 1) {
                $row = Delivery::findOrFail($deliveryId);
                throw new DeliveryError($row->driver_id !== null ? 'job_taken' : 'job_unavailable', 409);
            }

            return Delivery::findOrFail($deliveryId);
        });
    }

    /** Job di papan: disembunyikan dari driver ini. Job milik sendiri yang belum diambil barangnya: dilepas ke papan. */
    public function reject(User $driver, int $deliveryId): void
    {
        DB::transaction(function () use ($driver, $deliveryId) {
            $delivery = Delivery::whereKey($deliveryId)->lockForUpdate()->firstOrFail();

            if ($delivery->isDriver($driver)) {
                $delivery->advance(DeliveryStatus::Pending, ['driver_id' => null, 'assigned_at' => null]);
            } elseif ($delivery->status !== DeliveryStatus::Pending) {
                throw new DeliveryError($delivery->driver_id !== null ? 'job_taken' : 'job_unavailable', 409);
            }

            DB::table('delivery_rejections')->insertOrIgnore([
                'delivery_id' => $delivery->id, 'driver_id' => $driver->id, 'created_at' => now(),
            ]);
        });
    }

    /** Barang sudah diambil dari penjual. */
    public function pickup(User $driver, Delivery $delivery): Delivery
    {
        if (! $delivery->isDriver($driver)) {
            throw DeliveryError::forbidden();
        }
        $delivery->advance(DeliveryStatus::PickedUp, ['picked_up_at' => now()]);

        return $delivery;
    }

    public function arrive(User $driver, DeliveryStop $stop): DeliveryStop
    {
        $delivery = $this->ownDelivery($driver, $stop);
        if ($stop->status === StopStatus::Arrived) {
            return $stop; // ulangan dari jaringan yang putus-nyambung: tidak ada perubahan
        }
        if ($delivery->status !== DeliveryStatus::PickedUp) {
            throw DeliveryError::invalidTransition($delivery->status->value, 'arrived');
        }

        $changed = DeliveryStop::whereKey($stop->id)
            ->where('status', StopStatus::Pending->value)
            ->update(['status' => StopStatus::Arrived->value, 'arrived_at' => now()]);
        if ($changed !== 1) {
            throw DeliveryError::invalidTransition($stop->fresh()->status->value, 'arrived');
        }

        return $stop->refresh();
    }

    /**
     * Serah terima: kode 4 digit dari warga, atau foto bukti. Kode yang dikirim harus benar
     * (kode salah + foto tetap ditolak). Salah kode sebanyak batas mengunci jalur kode; jalur foto tetap ada.
     */
    public function handover(User $driver, DeliveryStop $stop, ?string $code, ?UploadedFile $photo, ?float $lat, ?float $lng): DeliveryStop
    {
        $this->ownDelivery($driver, $stop);
        if ($stop->status === StopStatus::Delivered) {
            return $stop;
        }
        if ($stop->status !== StopStatus::Arrived) {
            throw DeliveryError::invalidTransition($stop->status->value, 'delivered');
        }

        if ($code !== null) {
            $this->checkCode($stop, $code);
        }

        $path = $photo !== null ? $this->files->store($photo, 'delivery-proofs') : null;

        try {
            DB::transaction(function () use ($stop, $code, $path, $lat, $lng) {
                $changed = DeliveryStop::whereKey($stop->id)
                    ->where('status', StopStatus::Arrived->value)
                    ->update([
                        'status' => StopStatus::Delivered->value,
                        'delivered_at' => now(),
                        'handover_method' => $code !== null ? 'code' : 'photo',
                        'proof_photo' => $path,
                        'proof_lat' => $lat,
                        'proof_lng' => $lng,
                    ]);
                if ($changed !== 1) {
                    throw DeliveryError::invalidTransition($stop->fresh()->status->value, 'delivered');
                }
                $this->completeIfDone($stop->delivery_id);
            });
        } catch (\Throwable $e) {
            if ($path !== null) {
                $this->files->delete($path);
            }
            throw $e;
        }

        return $stop->refresh();
    }

    /** Catat tunai diterima. Sekali per titik; tunai itu langsung jadi tunai terutang driver. */
    public function collectCod(User $driver, DeliveryStop $stop, ?int $amount): DeliveryStop
    {
        $this->ownDelivery($driver, $stop);
        if (! $stop->hasCod()) {
            throw new DeliveryError('no_cod', 422);
        }
        if ($amount !== null && $amount !== $stop->cod_amount) {
            throw new DeliveryError('amount_mismatch', 422, ['expected' => $stop->cod_amount]);
        }
        if ($stop->cod_collected_at !== null) {
            return $stop;
        }
        if ($stop->status === StopStatus::Pending) {
            throw DeliveryError::invalidTransition('pending', 'cod');
        }

        DB::transaction(function () use ($driver, $stop) {
            $changed = DeliveryStop::whereKey($stop->id)->whereNull('cod_collected_at')->update(['cod_collected_at' => now()]);
            if ($changed === 1) {
                DriverEntry::record($driver->id, DriverEntry::COD_COLLECTED, $stop->cod_amount, $stop);
                $this->completeIfDone($stop->delivery_id);
            }
        });

        return $stop->refresh();
    }

    private function ownDelivery(User $driver, DeliveryStop $stop): Delivery
    {
        $delivery = $stop->delivery;
        if (! $delivery->isDriver($driver)) {
            throw DeliveryError::forbidden();
        }

        return $delivery;
    }

    /** Satu percobaan diambil secara atomik SEBELUM dibandingkan, jadi tebakan paralel pun tidak melewati batas. */
    private function checkCode(DeliveryStop $stop, string $code): void
    {
        $max = (int) config('delivery.handover_max_attempts');

        $reserved = DeliveryStop::whereKey($stop->id)->where('code_attempts', '<', $max)->increment('code_attempts');
        if ($reserved !== 1) {
            throw new DeliveryError('code_locked', 423);
        }

        if (! hash_equals($stop->handover_code, $code)) {
            $used = (int) DeliveryStop::whereKey($stop->id)->value('code_attempts');
            throw new DeliveryError('invalid_code', 422, ['attempts_left' => max(0, $max - $used)]);
        }
    }

    /** Job selesai bila semua titik diserahkan dan semua tunai COD sudah dicatat; upah masuk ledger sekali. */
    private function completeIfDone(int $deliveryId): void
    {
        $delivery = Delivery::whereKey($deliveryId)->lockForUpdate()->firstOrFail();
        if ($delivery->status !== DeliveryStatus::PickedUp) {
            return;
        }

        $open = DeliveryStop::where('delivery_id', $deliveryId)
            ->where(fn ($q) => $q->where('status', '!=', StopStatus::Delivered->value)
                ->orWhere(fn ($q) => $q->where('cod_amount', '>', 0)->whereNull('cod_collected_at')))
            ->exists();
        if ($open) {
            return;
        }

        $delivery->advance(DeliveryStatus::Completed, ['completed_at' => now()]);
        DriverEntry::record($delivery->driver_id, DriverEntry::JOB_FEE, $delivery->fee, $delivery);
    }
}
