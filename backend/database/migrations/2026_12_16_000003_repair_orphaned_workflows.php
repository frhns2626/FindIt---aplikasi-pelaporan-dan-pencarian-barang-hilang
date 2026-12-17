<?php

use App\Models\AuditLog;
use App\Models\Item;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        DB::transaction(function () {
            Item::where('status', Item::STATUS_TERVERIFIKASI)
                ->whereDoesntHave('claims', fn ($q) => $q->where('status', 'disetujui'))
                ->whereDoesntHave('foundReports', fn ($q) => $q->where('status', 'disetujui'))
                ->orderBy('id')->lockForUpdate()->each(function ($item) {
                    $item->update(['status' => Item::STATUS_AKTIF, 'closed_at' => null, 'closed_by' => null]);
                    AuditLog::record('item.orphaned_verification_repaired', $item);
                });
            Item::whereNotNull('assigned_officer_id')
                ->whereDoesntHave('assignedOfficer', fn ($q) => $q->where('role', 'petugas')->where('is_active', true))
                ->orderBy('id')->lockForUpdate()->each(function ($item) {
                    $item->update(['assigned_officer_id' => null, 'is_entrusted' => false]);
                    AuditLog::record('item.invalid_assignment_repaired', $item);
                });
        }, 3);
    }

    public function down(): void
    {
        // Invalid assignments and missing approved submissions cannot be recreated safely.
    }
};
