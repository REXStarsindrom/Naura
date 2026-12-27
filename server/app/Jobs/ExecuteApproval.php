<?php

namespace App\Jobs;

use App\Approvals\ActionFailed;
use App\Approvals\ActionRegistry;
use App\Enums\ApprovalStatus;
use App\Models\Approval;
use App\Models\AuditLog;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\DB;
use Throwable;

class ExecuteApproval implements ShouldQueue
{
    use Queueable;

    /** Kegagalan dicatat di baris approval, bukan diulang otomatis. */
    public int $tries = 1;

    public function __construct(public readonly int $approvalId) {}

    /**
     * Tepat sekali: aksi, status executed, dan audit satu transaksi pada baris yang terkunci.
     * Job yang terulang atau berjalan dua kali melihat status bukan approved dan tidak berbuat apa-apa.
     */
    public function handle(ActionRegistry $registry): void
    {
        try {
            DB::transaction(function () use ($registry) {
                $approval = Approval::whereKey($this->approvalId)->lockForUpdate()->first();
                if ($approval === null || $approval->status !== ApprovalStatus::Approved) {
                    return;
                }

                $result = $registry->handlerFor($approval->action_type)->execute($approval->payload);

                $approval->update(['status' => ApprovalStatus::Executed, 'executed_at' => now(), 'result' => $result]);
                AuditLog::record(null, 'approval.executed', $approval, [
                    'action_type' => $approval->action_type,
                    'decided_by' => $approval->decided_by,
                    'result' => $result,
                ]);
            });
        } catch (ActionFailed $e) {
            $this->markFailed($e->getMessage(), $e->getMessage());
        } catch (Throwable $e) {
            report($e);
            $this->markFailed('Terjadi galat di server saat menjalankan usulan ini.', $e->getMessage());
        }
    }

    /** Transaksi aksi sudah dibatalkan; catat kegagalannya di luar transaksi itu. */
    private function markFailed(string $message, string $detail): void
    {
        DB::transaction(function () use ($message, $detail) {
            $approval = Approval::whereKey($this->approvalId)->lockForUpdate()->first();
            if ($approval === null || $approval->status !== ApprovalStatus::Approved) {
                return;
            }

            $approval->update(['status' => ApprovalStatus::Failed, 'error' => $message]);
            AuditLog::record(null, 'approval.failed', $approval, [
                'action_type' => $approval->action_type,
                'decided_by' => $approval->decided_by,
                'error' => $detail,
            ]);
        });
    }
}
