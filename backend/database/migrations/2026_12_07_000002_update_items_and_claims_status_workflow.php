<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('items', function (Blueprint $table) {
            if (!Schema::hasColumn('items', 'assigned_officer_id')) {
                $table->foreignId('assigned_officer_id')
                    ->nullable()
                    ->after('user_id')
                    ->constrained('users')
                    ->nullOnDelete();
            }
            if (!Schema::hasColumn('items', 'is_entrusted')) {
                $table->boolean('is_entrusted')->default(false)->after('assigned_officer_id');
            }
            if (!Schema::hasColumn('items', 'is_flagged')) {
                $table->boolean('is_flagged')->default(false)->after('status');
            }
            if (!Schema::hasColumn('items', 'moderation_note')) {
                $table->text('moderation_note')->nullable()->after('is_flagged');
            }
            if (!Schema::hasColumn('items', 'closed_at')) {
                $table->timestamp('closed_at')->nullable()->after('moderation_note');
            }
            if (!Schema::hasColumn('items', 'closed_by')) {
                $table->foreignId('closed_by')
                    ->nullable()
                    ->after('closed_at')
                    ->constrained('users')
                    ->nullOnDelete();
            }
        });

        // Ubah kolom status items dan claims ke string agar konsisten dan fleksibel di MySQL/SQLite
        Schema::table('items', function (Blueprint $table) {
            $table->string('status', 30)->default('aktif')->change();
        });

        // Migrasi status lama -> status konsisten baru
        // 'menunggu' & 'diklaim' -> 'aktif' ("ada klaim masuk" tidak dicampur ke status item)
        // 'disetujui' -> 'terverifikasi' (klaim disetujui, menunggu serah terima fisik)
        DB::table('items')
            ->whereIn('status', ['menunggu', 'diklaim'])
            ->update(['status' => 'aktif']);

        DB::table('items')
            ->where('status', 'disetujui')
            ->update(['status' => 'terverifikasi']);

        Schema::table('claims', function (Blueprint $table) {
            $table->string('status', 30)->default('menunggu')->change();
        });
    }

    public function down(): void
    {
        DB::table('items')->where('status', 'aktif')->update(['status' => 'menunggu']);
        DB::table('items')->where('status', 'terverifikasi')->update(['status' => 'disetujui']);

        Schema::table('items', function (Blueprint $table) {
            if (Schema::hasColumn('items', 'assigned_officer_id')) {
                $table->dropConstrainedForeignId('assigned_officer_id');
            }
            if (Schema::hasColumn('items', 'closed_by')) {
                $table->dropConstrainedForeignId('closed_by');
            }
            foreach (['is_entrusted', 'is_flagged', 'moderation_note', 'closed_at'] as $col) {
                if (Schema::hasColumn('items', $col)) {
                    $table->dropColumn($col);
                }
            }
        });
    }
};
