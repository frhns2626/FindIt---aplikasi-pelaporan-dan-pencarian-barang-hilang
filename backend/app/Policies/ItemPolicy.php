<?php

namespace App\Policies;

use App\Models\Item;
use App\Models\User;

class ItemPolicy
{
    public function viewAny(?User $user): bool
    {
        return true;
    }

    public function view(?User $user, Item $item): bool
    {
        if ($item->is_flagged) {
            return $user !== null && ($user->isAdmin() || $item->isManagedBy($user));
        }
        return true;
    }

    public function create(User $user): bool
    {
        return (bool) $user->is_active;
    }

    public function update(User $user, Item $item): bool
    {
        return $item->isManagedBy($user) && $item->status === Item::STATUS_AKTIF;
    }

    public function delete(User $user, Item $item): bool
    {
        return $user->is_active && ($item->user_id === $user->id || $user->isAdmin())
            && ! $item->isAwaitingHandoff();
    }

    public function manageClaims(User $user, Item $item): bool
    {
        return $item->isManagedBy($user);
    }

    public function close(User $user, Item $item): bool
    {
        return $user->is_active && ($item->isManagedBy($user) || $user->isAdmin());
    }
}
