<?php

namespace App\Http\Middleware;

use App\Enums\UserRole;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Endpoint driver: peran mitra_antar DAN profil sudah diverifikasi admin. */
class EnsureVerifiedDriver
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();

        $profile = $user?->driverProfile;

        // Pendaftar yang belum diverifikasi diberi tahu itu alasannya (aplikasi menampilkan "menunggu verifikasi").
        if ($profile !== null && ! $profile->isVerified()) {
            return response()->json(['error' => 'driver_not_verified'], 403);
        }
        if ($user?->role !== UserRole::MitraAntar || $profile === null) {
            return response()->json(['error' => 'forbidden'], 403);
        }

        return $next($request);
    }
}
