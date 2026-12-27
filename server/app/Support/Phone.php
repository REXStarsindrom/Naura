<?php

namespace App\Support;

class Phone
{
    /**
     * "0812-3456-7890", "+62 812 3456 7890", "62812..." -> "+6281234567890".
     * Hanya nomor seluler Indonesia (diawali 8 setelah kode negara). null = tidak valid.
     */
    public static function normalize(string $input): ?string
    {
        $digits = preg_replace('/\D+/', '', $input) ?? '';

        if (str_starts_with($digits, '0')) {
            $digits = '62'.substr($digits, 1);
        } elseif (str_starts_with($digits, '8')) {
            $digits = '62'.$digits;
        }

        return preg_match('/^628\d{7,11}$/', $digits) === 1 ? '+'.$digits : null;
    }
}
