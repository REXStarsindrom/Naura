<?php

namespace App\Models;

use App\Approvals\ActionRegistry;
use App\Enums\ApprovalStatus;
use App\Enums\UserRole;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

#[Fillable([
    'agent', 'action_type', 'payload', 'assignee_id', 'status',
    'decided_by', 'decided_at', 'executed_at', 'result', 'error',
])]
class Approval extends Model
{
    protected function casts(): array
    {
        return [
            'status' => ApprovalStatus::class,
            'payload' => 'array',
            'result' => 'array',
            'decided_at' => 'datetime',
            'executed_at' => 'datetime',
        ];
    }

    public function assignee(): BelongsTo
    {
        return $this->belongsTo(User::class, 'assignee_id');
    }

    public function decider(): BelongsTo
    {
        return $this->belongsTo(User::class, 'decided_by');
    }

    /** Hanya penerima usulan atau admin yang boleh memutuskan. */
    public function canBeDecidedBy(User $user): bool
    {
        return $user->role === UserRole::Admin
            || ($this->assignee_id !== null && $this->assignee_id === $user->id);
    }

    /** Ringkasan bahasa manusia dari aksinya, dibuat dari data terkini. */
    public function describe(): array
    {
        $registry = app(ActionRegistry::class);

        return $registry->has($this->action_type)
            ? $registry->handlerFor($this->action_type)->describe($this->payload ?? [])
            : ['title' => $this->action_type, 'summary' => 'Aksi ini tidak dikenal server.'];
    }

    /** Bentuk JSON yang dibaca aplikasi. */
    public function toApi(): array
    {
        $text = $this->describe();

        return [
            'id' => $this->id,
            'agent' => $this->agent,
            'action_type' => $this->action_type,
            'title' => $text['title'],
            'summary' => $text['summary'],
            'status' => $this->status->value,
            'assignee' => $this->assignee?->only(['id', 'name']),
            'decided_at' => $this->decided_at?->toIso8601String(),
            'executed_at' => $this->executed_at?->toIso8601String(),
            'error' => $this->error,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
