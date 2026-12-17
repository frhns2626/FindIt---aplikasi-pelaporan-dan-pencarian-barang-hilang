<?php

namespace App\Http\Resources;

use App\Models\FoundReport;
use App\Models\Item;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class FoundReportResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $user = auth('sanctum')->user() ?? $request->user();
        $item = $this->item;
        $isHandler = $user && $item ? $item->isManagedBy($user) : false;
        $isFinder = $user ? $this->finder_id === $user->id : false;
        $canViewProof = $user && ($isHandler || $isFinder || $user->isAdmin());
        $canSeeContact = $this->status === FoundReport::STATUS_DISETUJUI && ($isHandler || $isFinder);

        $handler = $item?->handler();
        $primaryImg = $item?->primaryImage;

        return [
            'id' => $this->id,
            'item_id' => $this->item_id,
            'title' => $item?->title,
            'type' => $item?->type,
            'item_status' => $item?->status,
            'image_url' => $primaryImg ? ItemResource::resolveMediaUrl($primaryImg->image_path) : null,
            'found_location' => $canViewProof ? $this->found_location : null,
            'found_date' => $this->found_date?->format('d M Y'),
            'description' => $canViewProof ? $this->description : null,
            'proof_image_url' => ($canViewProof && $this->proof_image)
                ? url("/api/found-reports/{$this->id}/proof-image")
                : null,
            'status' => $this->status,
            'can_decide' => $user && $user->can('decide', $this->resource)
                && $this->status === FoundReport::STATUS_MENUNGGU
                && $item?->status === Item::STATUS_AKTIF && ! $item->is_flagged,
            'can_cancel' => $user ? $user->can('cancel', $this->resource) : false,
            'notes' => $canViewProof ? $this->notes : null,
            'date' => $this->created_at?->format('d M Y'),
            'finder' => $this->finder ? [
                'id' => $this->finder->id,
                'name' => $this->finder->name,
                'avatar' => $this->finder->avatar,
                'phone_number' => $canSeeContact ? $this->finder->phone_number : null,
            ] : null,
            'reporter' => $handler ? [
                'id' => $handler->id,
                'name' => $handler->name,
                'avatar' => $handler->avatar,
                'phone_number' => $canSeeContact ? $handler->phone_number : null,
            ] : null,
        ];
    }
}
