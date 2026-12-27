<?php

namespace App\Http\Controllers;

use App\Enums\DeliveryStatus;
use App\Exceptions\DeliveryError;
use App\Models\Delivery;
use App\Models\DriverEntry;
use App\Models\DriverProfile;
use App\Models\Remittance;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DriverMoneyController extends Controller
{
    /** Pendapatan (upah job) dan tunai terutang. Semua angka rupiah bulat, dihitung dari ledger. */
    public function earnings(Request $request): JsonResponse
    {
        $id = $request->user()->id;
        [$owed, $pending] = $this->cash($id);

        return response()->json([
            'earnings_total' => DriverEntry::sum($id, DriverEntry::JOB_FEE),
            'earnings_today' => (int) DriverEntry::where('driver_id', $id)
                ->where('kind', DriverEntry::JOB_FEE)
                ->where('created_at', '>=', now()->startOfDay())
                ->sum('amount'),
            'jobs_completed' => Delivery::where('driver_id', $id)->where('status', DeliveryStatus::Completed->value)->count(),
            'cash_owed' => $owed,
            'cash_pending_remittance' => $pending,
            'cash_remittable' => max(0, $owed - $pending),
            'entries' => DriverEntry::where('driver_id', $id)->orderByDesc('id')->limit(100)->get(),
        ]);
    }

    public function remittances(Request $request): JsonResponse
    {
        return response()->json(
            Remittance::where('driver_id', $request->user()->id)->orderByDesc('id')->limit(100)->get()
        );
    }

    /** Ajukan setoran. Tanpa `amount` = seluruh tunai yang belum diajukan. Admin yang mengonfirmasi. */
    public function remit(Request $request): JsonResponse
    {
        $data = $request->validate(['amount' => ['nullable', 'integer', 'min:1']]);
        $id = $request->user()->id;

        $remittance = DB::transaction(function () use ($id, $data) {
            // Serialkan pengajuan per driver supaya dua permintaan tidak sama-sama lolos batas.
            DriverProfile::where('user_id', $id)->lockForUpdate()->first();

            [$owed, $pending] = $this->cash($id);
            $remittable = $owed - $pending;
            if ($remittable <= 0) {
                throw new DeliveryError('nothing_to_remit', 422);
            }

            $amount = isset($data['amount']) ? (int) $data['amount'] : $remittable;
            if ($amount > $remittable) {
                throw new DeliveryError('amount_exceeds_owed', 422, ['remittable' => $remittable]);
            }

            return Remittance::create(['driver_id' => $id, 'amount' => $amount, 'status' => Remittance::PENDING]);
        });

        return response()->json($remittance->refresh(), 201);
    }

    /** @return array{0: int, 1: int} [tunai terutang, setoran pending] */
    private function cash(int $driverId): array
    {
        return [
            DriverEntry::cashOwed($driverId),
            (int) Remittance::where('driver_id', $driverId)->where('status', Remittance::PENDING)->sum('amount'),
        ];
    }
}
