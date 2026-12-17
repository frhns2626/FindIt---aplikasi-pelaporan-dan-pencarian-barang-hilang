<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\DecideFoundReportRequest;
use App\Http\Requests\Api\StoreFoundReportRequest;
use App\Http\Resources\FoundReportResource;
use App\Models\FoundReport;
use App\Models\Item;
use App\Services\ClaimWorkflowService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;

class FoundReportController extends Controller
{
    public function store(StoreFoundReportRequest $request, $itemId, ClaimWorkflowService $workflow)
    {
        $item = Item::findOrFail($itemId);
        Gate::authorize('create', [FoundReport::class, $item]);

        $report = $workflow->submitFoundReport(
            $request->user(),
            $item,
            $request->validated(),
            $request->file('proof_image')
        );

        return response()->json([
            'success' => true,
            'message' => 'Informasi temuan berhasil dikirim kepada pemilik laporan.',
            'data' => (new FoundReportResource($report))->resolve(),
        ], 201);
    }

    public function updateStatus(DecideFoundReportRequest $request, $id, ClaimWorkflowService $workflow)
    {
        $foundReport = FoundReport::with('item')->findOrFail($id);
        Gate::authorize('decide', $foundReport);

        $updated = $workflow->decideFoundReport(
            $request->user(),
            $foundReport,
            $request->validated('status'),
            $request->validated('notes')
        );

        return response()->json([
            'success' => true,
            'message' => "Status laporan temuan berhasil diubah menjadi {$updated->status}.",
            'data' => (new FoundReportResource($updated))->resolve(),
        ]);
    }

    public function cancel(Request $request, $id, ClaimWorkflowService $workflow)
    {
        $foundReport = FoundReport::with('item')->findOrFail($id);
        Gate::authorize('cancel', $foundReport);

        $cancelled = $workflow->cancelFoundReport($request->user(), $foundReport);

        return response()->json([
            'success' => true,
            'message' => 'Laporan temuan berhasil dibatalkan.',
            'data' => (new FoundReportResource($cancelled))->resolve(),
        ]);
    }

    public function showProof(Request $request, $id)
    {
        $foundReport = FoundReport::with('item')->findOrFail($id);
        Gate::authorize('viewProof', $foundReport);

        if (! $foundReport->proof_image || ! Storage::disk('local')->exists($foundReport->proof_image)) {
            abort(404, 'Lampiran temuan tidak tersedia.');
        }

        return response()->file(Storage::disk('local')->path($foundReport->proof_image));
    }

    public function myFoundReports(Request $request)
    {
        $reports = FoundReport::with([
            'item.primaryImage',
            'item.category',
            'item.location',
            'item.user',
            'item.assignedOfficer',
            'finder',
        ])
            ->where('finder_id', $request->user()->id)
            ->latest('id')
            ->paginate(20)
            ->through(fn ($report) => (new FoundReportResource($report))->resolve());

        return response()->json([
            'success' => true,
            'data' => $reports->items(),
            'meta' => ['current_page' => $reports->currentPage(), 'last_page' => $reports->lastPage()],
        ]);
    }
}
