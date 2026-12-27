<?php

namespace App\Http\Controllers;

use App\Actions\DeleteAccount;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AkunController extends Controller
{
    /** Menghapus akun pemanggil sendiri. Tidak ada id di rute, jadi akun orang lain tidak terjangkau. */
    public function destroy(Request $request, DeleteAccount $delete): JsonResponse
    {
        $delete($request->user());

        return response()->json(['ok' => true]);
    }
}
