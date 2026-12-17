<?php

namespace App\Policies;

use App\Models\Claim;
use App\Models\Item;
use App\Models\User;

class ClaimPolicy
{
    public function create(User $user, Item $item): bool
    {
        return $user->is_active
            && $item->type === Item::TYPE_DITEMUKAN
            && !$item->isManagedBy($user)
            && $item->status === Item::STATUS_AKTIF
            && !$item->is_flagged;
    }

    public function decide(User $user, Claim $claim): bool
    {
        return $claim->user_id !== $user->id
            && $claim->item !== null && $claim->item->isManagedBy($user);
    }

    public function cancel(User $user, Claim $claim): bool
    {
        return $claim->user_id === $user->id
            && $claim->status === Claim::STATUS_MENUNGGU;
    }

    public function viewProof(User $user, Claim $claim): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        if ($claim->user_id === $user->id) {
            return true;
        }

        return $claim->item !== null && $claim->item->isManagedBy($user);
    }
}
