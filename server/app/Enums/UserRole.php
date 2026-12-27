<?php

namespace App\Enums;

enum UserRole: string
{
    case Warga = 'warga';
    case MitraAntar = 'mitra_antar';
    case Penjual = 'penjual';
    case Admin = 'admin';
}
