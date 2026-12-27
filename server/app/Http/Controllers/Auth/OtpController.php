<?php

namespace App\Http\Controllers\Auth;

use App\Enums\UserRole;
use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\Otp\OtpService;
use App\Support\Phone;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class OtpController extends Controller
{
    public function request(Request $request, OtpService $otp): JsonResponse
    {
        $otp->request($this->phone($request));

        return response()->json(['ok' => true, 'expires_in' => config('naura.otp_ttl_minutes') * 60]);
    }

    public function verify(Request $request, OtpService $otp): JsonResponse
    {
        $phone = $this->phone($request);
        $code = $request->validate(['code' => ['required', 'digits:6']])['code'];

        $otp->verify($phone, $code);

        $user = User::firstOrCreate(['phone' => $phone], ['role' => UserRole::Warga, 'name' => '']);
        if ($user->phone_verified_at === null) {
            $user->forceFill(['phone_verified_at' => now()])->save();
        }

        return response()->json([
            'token' => $user->createToken('mobile')->plainTextToken,
            'user' => $user->load('rt')->toApi(),
        ]);
    }

    private function phone(Request $request): string
    {
        return Phone::normalize((string) $request->input('phone', ''))
            ?? throw ValidationException::withMessages(['phone' => 'Nomor HP tidak valid.']);
    }
}
