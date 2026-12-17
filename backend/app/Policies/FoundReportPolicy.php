<?php

namespace App\Policies;

use App\Models\FoundReport;
use App\Models\Item;
use App\Models\User;

class FoundReportPolicy
{
    public function create(User $user, Item $item): bool
    {
        return $user->is_active
            && $item->type === Item::TYPE_HILANG
            && !$item->isManagedBy($user)
            && $item->status === Item::STATUS_AKTIF
            && !$item->is_flagged;
    }

    public function decide(User $user, FoundReport $foundReport): bool
    {
        return $foundReport->finder_id !== $user->id
            && $foundReport->item !== null && $foundReport->item->isManagedBy($user);
    }

    public function cancel(User $user, FoundReport $foundReport): bool
    {
        return $foundReport->finder_id === $user->id
            && $foundReport->status === FoundReport::STATUS_MENUNGGU;
    }

    public function viewProof(User $user, FoundReport $foundReport): bool
    {
        if ($user->isAdmin()) {
            return true;
        }

        if ($foundReport->finder_id === $user->id) {
            return true;
        }

        return $foundReport->item !== null && $foundReport->item->isManagedBy($user);
    }
}
