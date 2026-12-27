<?php

namespace App\Approvals;

use App\Approvals\Handlers\ClosePatunganHandler;
use App\Approvals\Handlers\CreateDeliveryHandler;
use App\Approvals\Handlers\SetPriceHandler;
use App\Enums\ApprovalStatus;
use App\Models\Approval;
use App\Models\User;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\ValidationException;
use InvalidArgumentException;

class ActionRegistry
{
    /** @var array<string, class-string<ActionHandler>> */
    public const HANDLERS = [
        'close_patungan' => ClosePatunganHandler::class,
        'create_delivery' => CreateDeliveryHandler::class,
        'set_price' => SetPriceHandler::class,
    ];

    public function has(string $actionType): bool
    {
        return isset(self::HANDLERS[$actionType]);
    }

    public function handlerFor(string $actionType): ActionHandler
    {
        return app(self::HANDLERS[$actionType] ?? throw new InvalidArgumentException("Aksi tidak dikenal: {$actionType}"));
    }

    /**
     * Pintu masuk agen: membuat usulan (status pending). Tidak menjalankan apa pun.
     *
     * @throws ValidationException bila payload tidak sesuai aksinya
     */
    public function propose(string $agent, string $actionType, array $payload, ?User $assignee = null): Approval
    {
        $handler = $this->handlerFor($actionType);
        $payload = Validator::make($payload, $handler->rules())->validate();

        return Approval::create([
            'agent' => $agent,
            'action_type' => $actionType,
            'payload' => $payload,
            'assignee_id' => $assignee?->id,
            'status' => ApprovalStatus::Pending,
        ]);
    }
}
