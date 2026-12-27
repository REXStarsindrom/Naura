<?php

namespace App\Http\Controllers;

use App\Models\DeliveryStop;
use App\Services\DeliveryPresenter;
use App\Services\DriverJobs;
use App\Support\Geo;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DriverStopController extends Controller
{
    public function arrive(Request $request, DriverJobs $jobs, int $stop): JsonResponse
    {
        return $this->respond($jobs->arrive($request->user(), DeliveryStop::findOrFail($stop)));
    }

    /** `code` (4 digit dari warga) atau `photo` (bukti); minimal salah satu. Multipart bila ada foto. */
    public function handover(Request $request, DriverJobs $jobs, int $stop): JsonResponse
    {
        $data = $request->validate([
            'code' => ['required_without:photo', 'nullable', 'digits:4'],
            'photo' => ['required_without:code', 'nullable', 'file', 'image', 'mimes:jpg,jpeg,png', 'max:5120'],
            'lat' => ['nullable', 'numeric', 'between:'.Geo::LAT_MIN.','.Geo::LAT_MAX, 'required_with:lng'],
            'lng' => ['nullable', 'numeric', 'between:'.Geo::LNG_MIN.','.Geo::LNG_MAX, 'required_with:lat'],
        ]);

        return $this->respond($jobs->handover(
            $request->user(),
            DeliveryStop::findOrFail($stop),
            $data['code'] ?? null,
            $request->file('photo'),
            isset($data['lat']) ? (float) $data['lat'] : null,
            isset($data['lng']) ? (float) $data['lng'] : null,
        ));
    }

    /** Catat tunai COD diterima. `amount` opsional; bila ada harus sama dengan tagihan titik. */
    public function cod(Request $request, DriverJobs $jobs, int $stop): JsonResponse
    {
        $data = $request->validate(['amount' => ['nullable', 'integer', 'min:1']]);

        return $this->respond($jobs->collectCod($request->user(), DeliveryStop::findOrFail($stop), isset($data['amount']) ? (int) $data['amount'] : null));
    }

    private function respond(DeliveryStop $stop): JsonResponse
    {
        $stop->load('user', 'delivery');

        return response()->json([
            'stop' => DeliveryPresenter::driverStop($stop),
            'delivery_status' => $stop->delivery->status->value,
        ]);
    }
}
