<?php

namespace App\Http\Controllers;

use App\Support\Geo;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AddressController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        return response()->json(['address' => $request->user()->addressApi()]);
    }

    /** Alamat rumah dari pin peta. Koordinat harus di dalam Indonesia. */
    public function update(Request $request): JsonResponse
    {
        $data = $request->validate([
            'lat' => ['required', 'numeric', 'between:'.Geo::LAT_MIN.','.Geo::LAT_MAX],
            'lng' => ['required', 'numeric', 'between:'.Geo::LNG_MIN.','.Geo::LNG_MAX],
            'text' => ['required', 'string', 'min:3', 'max:255'],
        ]);

        $user = $request->user();
        $user->forceFill([
            'address_lat' => $data['lat'],
            'address_lng' => $data['lng'],
            'address_text' => trim($data['text']),
        ])->save();

        return response()->json(['address' => $user->refresh()->addressApi()]);
    }
}
