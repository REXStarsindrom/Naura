<?php

namespace App\Exceptions;

use Illuminate\Http\JsonResponse;
use RuntimeException;

class AccountDeletionBlocked extends RuntimeException
{
    public const ACTIVE_PARTICIPATION = 'account_has_active_participation';

    public const WALLET_NOT_EMPTY = 'account_wallet_not_empty';

    /** @param  non-empty-list<string>  $reasons  Kode alasan, yang pertama jadi `error`. */
    public function __construct(
        public readonly array $reasons,
        public readonly int $balance,
        public readonly int $activeParticipations,
    ) {
        parent::__construct($reasons[0]);
    }

    public function render(): JsonResponse
    {
        return response()->json([
            'error' => $this->reasons[0],
            'reasons' => $this->reasons,
            'balance' => $this->balance,
            'active_participations' => $this->activeParticipations,
        ], 409);
    }
}
