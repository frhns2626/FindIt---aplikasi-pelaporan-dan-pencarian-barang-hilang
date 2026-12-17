<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\CloseItemRequest;
use App\Http\Requests\Api\StoreItemRequest;
use App\Http\Requests\Api\UpdateItemRequest;
use App\Http\Resources\ItemResource;
use App\Models\Item;
use App\Models\ItemImage;
use App\Services\ClaimWorkflowService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;

class ItemController extends Controller
{
    public function homeFeed()
    {
        $baseQuery = fn () => Item::feed(auth('sanctum')->user())->where('is_flagged', false);

        $recentLost = $baseQuery()
            ->where('type', Item::TYPE_HILANG)
            ->latest()
            ->take(6)
            ->get()
            ->map(fn ($item) => (new ItemResource($item))->resolve());

        $recentFound = $baseQuery()
            ->where('type', Item::TYPE_DITEMUKAN)
            ->latest()
            ->take(6)
            ->get()
            ->map(fn ($item) => (new ItemResource($item))->resolve());

        return response()->json([
            'success' => true,
            'data' => [
                'recent_lost' => $recentLost,
                'recent_found' => $recentFound,
            ],
        ]);
    }

    public function index(Request $request)
    {
        $query = Item::feed(auth('sanctum')->user())->where('is_flagged', false);

        if ($request->filled('search')) {
            $search = $request->string('search')->trim()->toString();
            $query->where(function ($q) use ($search) {
                $q->where('title', 'like', "%{$search}%")
                    ->orWhere('description', 'like', "%{$search}%")
                    ->orWhere('specific_location', 'like', "%{$search}%");
            });
        }

        if ($request->filled('type') && in_array($request->type, [Item::TYPE_HILANG, Item::TYPE_DITEMUKAN], true)) {
            $query->where('type', $request->type);
        }

        if ($request->filled('category_id')) {
            $query->where('category_id', (int) $request->category_id);
        }

        if ($request->filled('location_id')) {
            $query->where('location_id', (int) $request->location_id);
        }

        if ($request->filled('status') && in_array($request->status, Item::STATUSES, true)) {
            $query->where('status', $request->status);
        }

        $perPage = min(max((int) $request->get('per_page', 12), 1), 50);
        $items = $query->latest()->paginate($perPage);
        $items->setCollection(
            $items->getCollection()->map(fn ($item) => (new ItemResource($item))->resolve())
        );

        return response()->json([
            'success' => true,
            'data' => $items,
        ]);
    }

    public function store(StoreItemRequest $request)
    {
        $validated = $request->validated();
        $user = $request->user();

        $isEntrusted = $user->isPetugas()
            && $validated['type'] === Item::TYPE_DITEMUKAN
            && $request->boolean('is_entrusted');

        $storedPaths = [];
        try {
            $item = DB::transaction(function () use ($validated, $user, $isEntrusted, $request, &$storedPaths) {
                $item = Item::create([
                    'user_id' => $user->id,
                    'assigned_officer_id' => $isEntrusted ? $user->id : null,
                    'is_entrusted' => $isEntrusted,
                    'category_id' => $validated['category_id'],
                    'location_id' => $validated['location_id'],
                    'type' => $validated['type'],
                    'title' => $validated['title'],
                    'description' => $validated['description'] ?? null,
                    'specific_location' => $validated['specific_location'] ?? null,
                    'incident_date' => $validated['incident_date'],
                    'status' => Item::STATUS_AKTIF,
                ]);

                if ($request->hasFile('photos')) {
                    $isFirst = true;
                    foreach ($request->file('photos') as $photo) {
                        $path = $photo->store('items', 'public');
                        if (! $path) {
                            abort(503, 'Foto belum dapat disimpan. Silakan coba lagi.');
                        }
                        $storedPaths[] = $path;
                        ItemImage::create([
                            'item_id' => $item->id,
                            'image_path' => '/storage/'.$path,
                            'is_primary' => $isFirst,
                        ]);
                        $isFirst = false;
                    }
                }

                return $item;
            });
        } catch (\Throwable $e) {
            Storage::disk('public')->delete($storedPaths);
            throw $e;
        }

        $item->load(['category', 'location', 'primaryImage', 'images', 'user', 'assignedOfficer']);

        return response()->json([
            'success' => true,
            'message' => 'Laporan barang berhasil diterbitkan',
            'data' => (new ItemResource($item, true))->resolve(),
        ], 201);
    }

    public function show($id, Request $request)
    {
        $item = Item::with([
            'category',
            'location',
            'images',
            'primaryImage',
            'user',
            'assignedOfficer',
            'claims.user',
            'foundReports.finder',
        ])->findOrFail($id);

        $currentUser = auth('sanctum')->user() ?? $request->user();
        Gate::forUser($currentUser)->authorize('view', $item);

        return response()->json([
            'success' => true,
            'data' => (new ItemResource($item, true))->resolve(),
        ]);
    }

    public function update(UpdateItemRequest $request, $id)
    {
        $item = Item::findOrFail($id);
        Gate::authorize('update', $item);

        $item->update($request->validated());
        $item->load(['category', 'location', 'primaryImage', 'images', 'user', 'assignedOfficer']);

        return response()->json([
            'success' => true,
            'message' => 'Laporan berhasil diperbarui',
            'data' => (new ItemResource($item, true))->resolve(),
        ]);
    }

    public function destroy(Request $request, $id, ClaimWorkflowService $workflow)
    {
        $item = Item::findOrFail($id);
        $workflow->deleteItem($request->user(), $item);

        return response()->json([
            'success' => true,
            'message' => 'Laporan berhasil dihapus',
        ]);
    }

    public function close(CloseItemRequest $request, $id, ClaimWorkflowService $workflow)
    {
        $item = Item::findOrFail($id);
        Gate::authorize('close', $item);

        $closed = $workflow->closeItem(
            $request->user(),
            $item,
            $request->validated('notes')
        );

        return response()->json([
            'success' => true,
            'message' => 'Laporan berhasil ditutup setelah serah terima.',
            'data' => (new ItemResource($closed, true))->resolve(),
        ]);
    }
}
