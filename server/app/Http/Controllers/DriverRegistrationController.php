<?php

namespace App\Http\Controllers;

use App\Enums\UserRole;
use App\Exceptions\DeliveryError;
use App\Models\DriverProfile;
use App\Services\PrivateFileStore;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DriverRegistrationController extends Controller
{
    /** Status pendaftaran, bisa dibaca sebelum diverifikasi: none, pending, atau verified. */
    public function show(Request $request): JsonResponse
    {
        return response()->json($this->payload($request->user()->driverProfile));
    }

    /**
     * Daftar jadi mitra antar (multipart). Peran baru berubah menjadi mitra_antar setelah admin
     * memverifikasi (php artisan driver:verify). Mengirim ulang saat masih pending mengganti data.
     */
    public function store(Request $request, PrivateFileStore $files): JsonResponse
    {
        $user = $request->user();
        if ($user->role !== UserRole::Warga && $user->role !== UserRole::MitraAntar) {
            throw DeliveryError::forbidden();
        }

        $profile = $user->driverProfile;
        if ($profile?->isVerified()) {
            throw new DeliveryError('already_verified', 409);
        }

        $request->merge(['plate' => strtoupper(preg_replace('/\s+/', ' ', trim((string) $request->input('plate'))))]);
        $data = $request->validate([
            'vehicle' => ['required', 'string', 'min:2', 'max:60'],
            'plate' => ['required', 'string', 'regex:/^[A-Z]{1,2} ?\d{1,4} ?[A-Z]{0,3}$/'],
            'ktp' => ['required', 'file', 'image', 'mimes:jpg,jpeg,png', 'max:5120'],
        ], ['plate.regex' => 'Plat nomor tidak valid.']);

        $newPath = $files->store($request->file('ktp'), 'ktp');
        $oldPath = $profile?->ktp_path;

        $profile = DriverProfile::updateOrCreate(
            ['user_id' => $user->id],
            ['vehicle' => trim($data['vehicle']), 'plate' => $data['plate'], 'ktp_path' => $newPath],
        );
        if ($oldPath !== null) {
            $files->delete($oldPath);
        }

        return response()->json($this->payload($profile), $profile->wasRecentlyCreated ? 201 : 200);
    }

    private function payload(?DriverProfile $profile): array
    {
        if ($profile === null) {
            return ['status' => 'none', 'vehicle' => null, 'plate' => null, 'verified_at' => null];
        }

        return [
            'status' => $profile->isVerified() ? 'verified' : 'pending',
            'vehicle' => $profile->vehicle,
            'plate' => $profile->plate,
            'verified_at' => $profile->verified_at,
        ];
    }
}
