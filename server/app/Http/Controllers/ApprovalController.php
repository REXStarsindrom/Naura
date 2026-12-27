<?php

namespace App\Http\Controllers;

use App\Approvals\DecideApproval;
use App\Enums\ApprovalStatus;
use App\Enums\UserRole;
use App\Models\Approval;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class ApprovalController extends Controller
{
    /** Warga melihat usulan yang ditugaskan kepadanya; admin melihat semuanya. Yang menunggu di atas. */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $status = $request->validate(['status' => ['nullable', Rule::enum(ApprovalStatus::class)]])['status'] ?? null;

        $items = Approval::with('assignee:id,name')
            ->when($user->role !== UserRole::Admin, fn ($q) => $q->where('assignee_id', $user->id))
            ->when($status, fn ($q) => $q->where('status', $status))
            ->orderByRaw("CASE WHEN status = 'pending' THEN 0 ELSE 1 END")
            ->orderByDesc('id')
            ->limit(100)
            ->get()
            ->map->toApi();

        return response()->json($items);
    }

    public function decide(Request $request, Approval $approval, DecideApproval $decide): JsonResponse
    {
        $decision = $request->validate(['decision' => ['required', 'in:approve,reject']])['decision'];

        return response()->json($decide($approval, $request->user(), $decision === 'approve')->load('assignee:id,name')->toApi());
    }
}
