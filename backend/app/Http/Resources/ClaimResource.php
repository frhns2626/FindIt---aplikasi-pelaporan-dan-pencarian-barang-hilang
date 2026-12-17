<?php

namespace App\Http\Resources;

use App\Models\Claim;
use App\Models\Item;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ClaimResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $user = auth('sanctum')->user() ?? $request->user();
        $item = $this->item;
        $isHandler = $user && $item ? $item->isManagedBy($user) : false;
        $isClaimant = $user ? $this->user_id === $user->id : false;
        $canViewProof = $user && ($isHandler || $isClaimant || $user->isAdmin());
        $canSeeContact = $this->status === Claim::STATUS_DISETUJUI && ($isHandler || $isClaimant);

        $handler = $item?->handler();
        $primaryImg = $item?->primaryImage;

        return [
            'id' => $this->id,
            'item_id' => $this->item_id,
            'title' => $item?->title,
            'type' => $item?->type,
            'item_status' => $item?->status,
            'location_name' => $item?->location?->name,
            'category_name' => $item?->category?->name,
            'image_url' => $primaryImg ? ItemResource::resolveMediaUrl($primaryImg->image_path) : null,
            'status' => $this->status,
            'claim_status' => $this->status,
            'can_decide' => $user && $user->can('decide', $this->resource)
                && $this->status === Claim::STATUS_MENUNGGU
                && $item?->status === Item::STATUS_AKTIF && ! $item->is_flagged,
            'can_cancel' => $user ? $user->can('cancel', $this->resource) : false,
            'proof_description' => $canViewProof ? $this->proof_description : null,
            'proof_image_url' => ($canViewProof && $this->proof_image)
                ? url("/api/claims/{$this->id}/proof-image")
                : null,
            'notes' => $canViewProof ? $this->notes : null,
            'date' => $this->created_at?->format('d M Y'),
            'claimant' => $this->user ? [
                'id' => $this->user->id,
                'name' => $this->user->name,
                'avatar' => $this->user->avatar,
                'phone_number' => $canSeeContact ? $this->user->phone_number : null,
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
