<?php

namespace App\Http\Controllers;

use App\Enums\DeliveryStatus;
use App\Enums\StopStatus;
use App\Enums\UserRole;
use App\Exceptions\RoutingUnavailable;
use App\Models\Delivery;
use App\Models\Participation;
use App\Services\DeliveryPresenter;
use App\Services\DeliveryRoutes;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class DeliveryController extends Controller
{
    /** Pengantaran dari patungan yang Ibu ikuti, terbaru dulu. */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $patunganIds = Participation::where('user_id', $user->id)
            ->whereNotIn('status', [Participation::REFUNDED, Participation::CANCELLED])
            ->select('patungan_id');

        $items = Delivery::with(['patungan', 'driver.driverProfile', 'stops'])
            ->whereIn('patungan_id', $patunganIds)
            ->orderByDesc('id')
            ->limit(50)
            ->get();

        return response()->json($items->map(fn (Delivery $d) => DeliveryPresenter::forWarga($d, $user))->all());
    }

    public function show(Request $request, Delivery $delivery): JsonResponse
    {
        Gate::authorize('view', $delivery);

        $user = $request->user();
        $delivery->load(['patungan', 'driver.driverProfile', 'stops.user']);

        // Driver dan admin tidak pernah mendapat kode serah terima, apa pun peran lainnya.
        if ($delivery->isDriver($user) || $user->role === UserRole::Admin) {
            return response()->json(DeliveryPresenter::jobDetail($delivery, true));
        }

        return response()->json(DeliveryPresenter::forWarga($delivery, $user));
    }

    /**
     * Rencana rute sisa titik. Driver dan admin: semua titik dalam urutan kunjungan. Peserta: polyline
     * yang sama tetapi hanya titik miliknya (koordinat rumah warga lain tidak ikut keluar).
     */
    public function route(Request $request, Delivery $delivery, DeliveryRoutes $routes): JsonResponse
    {
        Gate::authorize('view', $delivery);

        $user = $request->user();
        $delivery->load(['patungan', 'driver.driverProfile', 'stops']);

        $plan = $routes->plan($delivery);
        if ($plan === null) {
            return response()->json(['origin' => null, 'polyline' => null, 'distance_m' => 0, 'duration_s' => 0, 'eta_at' => null, 'stops' => []]);
        }

        if (! $delivery->isDriver($user) && $user->role !== UserRole::Admin) {
            $mine = DeliveryPresenter::myStop($delivery, $user);
            $plan['stops'] = array_values(array_filter($plan['stops'], fn (array $s) => $s['id'] === $mine?->id));
        }

        return response()->json($plan);
    }

    /** Pelacakan untuk warga peserta: posisi terakhir driver (hanya saat diantar), status, ETA ke titik Ibu. */
    public function track(Request $request, Delivery $delivery, DeliveryRoutes $routes): JsonResponse
    {
        Gate::authorize('track', $delivery);

        $user = $request->user();
        $delivery->load(['patungan', 'driver.driverProfile', 'stops']);
        $profile = $delivery->driver?->driverProfile;
        $mine = DeliveryPresenter::myStop($delivery, $user);
        $enRoute = $delivery->status === DeliveryStatus::PickedUp;

        $position = null;
        if ($enRoute && $profile?->last_lat !== null && $profile?->last_lng !== null) {
            $position = [
                'lat' => $profile->last_lat,
                'lng' => $profile->last_lng,
                'recorded_at' => $profile->last_seen_at,
                'age_seconds' => $profile->last_seen_at === null ? null : max(0, (int) $profile->last_seen_at->diffInSeconds(now())),
            ];
        }

        return response()->json([
            'delivery_id' => $delivery->id,
            'status' => $delivery->status->value,
            'fulfillment' => $delivery->fulfillment->value,
            'driver' => $delivery->driver === null ? null : [
                'name' => $delivery->driver->name,
                'vehicle' => $profile?->vehicle,
                'plate' => $profile?->plate,
            ],
            'position' => $position,
            'eta' => $enRoute && $mine !== null && $mine->status !== StopStatus::Delivered ? $this->eta($routes, $delivery, $mine->id) : null,
            'my_stop' => $mine === null ? null : [
                'id' => $mine->id,
                'status' => $mine->status->value,
                'arrived_at' => $mine->arrived_at,
                'delivered_at' => $mine->delivered_at,
            ],
            'timeline' => [
                'created_at' => $delivery->created_at,
                'assigned_at' => $delivery->assigned_at,
                'picked_up_at' => $delivery->picked_up_at,
                'completed_at' => $delivery->completed_at,
            ],
        ]);
    }

    /** ETA tiba di titik ini menurut rencana rute; null bila routing sedang tidak tersedia (pelacakan tetap jalan). */
    private function eta(DeliveryRoutes $routes, Delivery $delivery, int $stopId): ?array
    {
        try {
            $plan = $routes->plan($delivery);
        } catch (RoutingUnavailable) {
            return null;
        }

        foreach ($plan['stops'] ?? [] as $index => $stop) {
            if ($stop['id'] === $stopId) {
                return ['seconds' => $stop['eta_s'], 'at' => $stop['eta_at'], 'stops_before' => $index];
            }
        }

        return null;
    }
}
