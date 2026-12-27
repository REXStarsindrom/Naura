<?php

namespace App\Approvals;

use App\Enums\ApprovalStatus;
use App\Exceptions\ApprovalAlreadyDecided;
use App\Jobs\ExecuteApproval;
use App\Models\Approval;
use App\Models\AuditLog;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Symfony\Component\HttpKernel\Exception\HttpException;

/** Satu pintu keputusan, dipakai API dan panel admin supaya aturannya tidak bercabang. */
class DecideApproval
{
    /**
     * @param  bool  $approve  true = setuju (aksi dijalankan job), false = tolak (tidak ada efek)
     *
     * @throws HttpException 403 bila bukan penerima atau admin
     * @throws ApprovalAlreadyDecided 409 bila sudah diputuskan
     */
    public function __invoke(Approval $approval, User $actor, bool $approve): Approval
    {
        abort_unless($approval->canBeDecidedBy($actor), 403, 'Usulan ini bukan untuk Anda.');

        DB::transaction(function () use ($approval, $actor, $approve) {
            // Kunci baris: dua keputusan bersamaan tidak bisa sama-sama lolos dari pengecekan status.
            $locked = Approval::whereKey($approval->id)->lockForUpdate()->firstOrFail();
            if ($locked->status !== ApprovalStatus::Pending) {
                throw new ApprovalAlreadyDecided($locked->status);
            }

            $locked->update([
                'status' => $approve ? ApprovalStatus::Approved : ApprovalStatus::Rejected,
                'decided_by' => $actor->id,
                'decided_at' => now(),
            ]);

            AuditLog::record($actor, $approve ? 'approval.approved' : 'approval.rejected', $locked, [
                'action_type' => $locked->action_type,
                'payload' => $locked->payload,
                'agent' => $locked->agent,
            ]);
        });

        // Setelah commit, supaya worker tidak mengambil baris yang belum tersimpan.
        if ($approve) {
            ExecuteApproval::dispatch($approval->id);
        }

        return $approval->fresh();
    }
}
