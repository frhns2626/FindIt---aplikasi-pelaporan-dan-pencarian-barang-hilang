<?php

namespace App\Services;

use App\Models\AuditLog;
use App\Models\Claim;
use App\Models\FoundReport;
use App\Models\Item;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class AccountManagementService
{
    public function delete(User $user): void
    {
        DB::transaction(function () use ($user) {
            // Prevent new claims/reports from adding an FK reference during deletion.
            User::whereKey($user->id)->lockForUpdate()->firstOrFail();
            // Include pending submissions so a concurrent approval cannot escape this check.
            $items = Item::where('user_id', $user->id)
                ->orWhere('assigned_officer_id', $user->id)
                ->orWhereHas('claims', fn ($q) => $q->where('user_id', $user->id))
                ->orWhereHas('foundReports', fn ($q) => $q->where('finder_id', $user->id))
                ->orderBy('id')->lockForUpdate()->get();
            foreach ($items as $item) {
                $participatesInHandoff = $item->user_id === $user->id
                    || $item->assigned_officer_id === $user->id
                    || $item->claims()->where('user_id', $user->id)->where('status', Claim::STATUS_DISETUJUI)->exists()
                    || $item->foundReports()->where('finder_id', $user->id)->where('status', FoundReport::STATUS_DISETUJUI)->exists();
                if ($item->isAwaitingHandoff() && $participatesInHandoff) {
                    throw ValidationException::withMessages([
                        'user' => 'Akun masih terlibat serah terima. Selesaikan laporan dan alihkan penugasan sebelum menghapus akun.',
                    ]);
                }
            }
            AuditLog::record('account.deleted', $user, ['name' => $user->name, 'role' => $user->role]);
            $this->releaseAssignments($user);
            $user->items()->each(fn ($item) => $item->delete());
            $user->claims()->each(fn ($claim) => $claim->delete());
            $user->foundReports()->each(fn ($report) => $report->delete());
            app(MediaStorageService::class)->deleteAfterCommit('public', $user->getRawOriginal('avatar'));
            $user->tokens()->delete();
            DB::table('sessions')->where('user_id', $user->id)->delete();
            $user->delete();
        }, 3);
    }

    public function releaseAssignments(User $user): void
    {
        Item::where('assigned_officer_id', $user->id)->orderBy('id')->lockForUpdate()->each(function ($item) {
            $item->update(['assigned_officer_id' => null, 'is_entrusted' => false]);
            AuditLog::record('item.officer_released', $item);
            Notification::create([
                'user_id' => $item->user_id,
                'title' => 'Penugasan Petugas Berubah',
                'message' => "Petugas untuk '{$item->title}' tidak lagi bertugas. Pelapor menjadi kontak sementara; hubungi Admin untuk penugasan baru.",
                'type' => 'system_info', 'reference_id' => $item->id, 'is_read' => false,
            ]);
        });
    }
}
