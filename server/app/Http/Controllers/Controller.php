<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

abstract class Controller
{
    /** Wajib di endpoint yang membuat data: app mencoba lagi dengan kunci yang sama saat sinyal putus. */
    protected function idempotencyKey(Request $request): string
    {
        $key = (string) $request->header('Idempotency-Key', '');
        if (strlen($key) < 8 || strlen($key) > 64) {
            throw ValidationException::withMessages(['idempotency_key' => 'Header Idempotency-Key wajib (8-64 karakter).']);
        }

        return $key;
    }
}
