<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\DecideClaimRequest;
use App\Http\Requests\Api\StoreClaimRequest;
use App\Http\Resources\ClaimResource;
use App\Http\Resources\ItemResource;
use App\Models\Claim;
use App\Models\Item;
use App\Services\ClaimWorkflowService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;

class ClaimController extends Controller
{
    public function store(StoreClaimRequest $request, $itemId, ClaimWorkflowService $workflow)
    {
        $item = Item::findOrFail($itemId);
        Gate::authorize('create', [Claim::class, $item]);

        $claim = $workflow->submitClaim(
            $request->user(),
            $item,
            $request->validated('proof_description'),
            $request->file('proof_image')
        );

        return response()->json([
            'success' => true,
            'message' => 'Pengajuan klaim berhasil dikirim untuk diperiksa.',
            'data' => (new ClaimResource($claim))->resolve(),
        ], 201);
    }

    public function updateStatus(DecideClaimRequest $request, $claimId, ClaimWorkflowService $workflow)
    {
        $claim = Claim::with('item')->findOrFail($claimId);
        Gate::authorize('decide', $claim);

        $updated = $workflow->decideClaim(
            $request->user(),
            $claim,
            $request->validated('status'),
            $request->validated('notes')
        );

        return response()->json([
            'success' => true,
            'message' => "Status klaim berhasil diubah menjadi {$updated->status}.",
            'data' => (new ClaimResource($updated))->resolve(),
        ]);
    }

    public function cancel(Request $request, $claimId, ClaimWorkflowService $workflow)
    {
        $claim = Claim::with('item')->findOrFail($claimId);
        Gate::authorize('cancel', $claim);

        $cancelled = $workflow->cancelClaim($request->user(), $claim);

        return response()->json([
            'success' => true,
            'message' => 'Pengajuan klaim berhasil dibatalkan.',
            'data' => (new ClaimResource($cancelled))->resolve(),
        ]);
    }

    public function showProof(Request $request, $claimId)
    {
        $claim = Claim::with('item')->findOrFail($claimId);
        Gate::authorize('viewProof', $claim);

        if (! $claim->proof_image || ! Storage::disk('local')->exists($claim->proof_image)) {
            abort(404, 'File bukti tidak ditemukan.');
        }

        return response()->file(Storage::disk('local')->path($claim->proof_image));
    }

    public function myReports(Request $request)
    {
        $user = $request->user();

        $items = Item::feed($user)
            ->where(function ($q) use ($user) {
                $q->where('user_id', $user->id);
                if ($user->isPetugas()) {
                    $q->orWhere('assigned_officer_id', $user->id);
                }
            })
            ->latest('id')
            ->paginate(20)
            ->through(fn ($item) => (new ItemResource($item))->resolve());

        return response()->json([
            'success' => true,
            'data' => $items->items(),
            'meta' => ['current_page' => $items->currentPage(), 'last_page' => $items->lastPage()],
        ]);
    }

    public function myClaims(Request $request)
    {
        $claims = Claim::with([
            'item.primaryImage',
            'item.category',
            'item.location',
            'item.user',
            'item.assignedOfficer',
            'user',
        ])
            ->where('user_id', $request->user()->id)
            ->latest('id')
            ->paginate(20)
            ->through(fn ($claim) => (new ClaimResource($claim))->resolve());

        return response()->json([
            'success' => true,
            'data' => $claims->items(),
            'meta' => ['current_page' => $claims->currentPage(), 'last_page' => $claims->lastPage()],
        ]);
    }
}
