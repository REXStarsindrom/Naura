<?php

namespace App\Http\Controllers;

use App\Models\Rt;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MeController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        return response()->json($request->user()->load('rt')->toApi());
    }

    public function update(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:60'],
            'rt_id' => ['required', 'integer', 'exists:rts,id'],
        ]);

        $request->user()->update($data);

        return response()->json($request->user()->load('rt')->toApi());
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['ok' => true]);
    }

    public function rts(): JsonResponse
    {
        return response()->json(Rt::orderBy('name')->get());
    }
}
