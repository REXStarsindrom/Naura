<?php

namespace App\Http\Controllers;

use App\Enums\DeliveryStatus;
use App\Exceptions\DeliveryError;
use App\Models\Delivery;
use App\Services\DeliveryPresenter;
use App\Services\DriverJobs;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class DriverJobController extends Controller
{
    /** Papan job: yang belum diambil dan belum ditolak driver ini. */
    public function index(Request $request): JsonResponse
    {
        $driver = $request->user();

        $jobs = Delivery::with(['patungan', 'stops'])
            ->where('status', DeliveryStatus::Pending->value)
            ->whereNull('driver_id')
            ->whereNotIn('id', DB::table('delivery_rejections')->where('driver_id', $driver->id)->select('delivery_id'))
            ->orderBy('id')
            ->limit(50)
            ->get();

        $position = $this->position($request);

        return response()->json($jobs->map(fn (Delivery $d) => DeliveryPresenter::jobSummary($d, $position))->all());
    }

    /** Job milik driver ini, terbaru dulu. */
    public function mine(Request $request): JsonResponse
    {
        $jobs = Delivery::with(['patungan', 'stops'])
            ->where('driver_id', $request->user()->id)
            ->orderByDesc('id')
            ->limit(50)
            ->get();

        $position = $this->position($request);

        return response()->json($jobs->map(fn (Delivery $d) => DeliveryPresenter::jobSummary($d, $position))->all());
    }

    public function show(Request $request, int $delivery): JsonResponse
    {
        // Tanpa implicit binding: middleware peran/verifikasi harus menolak (403) sebelum id dicari (404).
        $delivery = Delivery::findOrFail($delivery);
        $own = $delivery->isDriver($request->user());
        if (! $own && ($delivery->status !== DeliveryStatus::Pending || $delivery->driver_id !== null)) {
            throw DeliveryError::forbidden();
        }

        $delivery->load(['patungan', 'stops.user']);

        return response()->json(DeliveryPresenter::jobDetail($delivery, $own, $this->position($request)));
    }

    public function accept(Request $request, DriverJobs $jobs, int $delivery): JsonResponse
    {
        $accepted = $jobs->accept($request->user(), $delivery);

        return response()->json(DeliveryPresenter::jobDetail($accepted->load(['patungan', 'stops.user']), true, $this->position($request)));
    }

    public function reject(Request $request, DriverJobs $jobs, int $delivery): JsonResponse
    {
        $jobs->reject($request->user(), $delivery);

        return response()->json(['ok' => true]);
    }

    public function pickup(Request $request, DriverJobs $jobs, int $delivery): JsonResponse
    {
        $picked = $jobs->pickup($request->user(), Delivery::findOrFail($delivery));

        return response()->json(DeliveryPresenter::jobDetail($picked->load(['patungan', 'stops.user']), true, $this->position($request)));
    }

    /** @return array{0: float, 1: float}|null */
    private function position(Request $request): ?array
    {
        $profile = $request->user()->driverProfile;

        return $profile?->last_lat !== null && $profile?->last_lng !== null ? [$profile->last_lat, $profile->last_lng] : null;
    }
}
