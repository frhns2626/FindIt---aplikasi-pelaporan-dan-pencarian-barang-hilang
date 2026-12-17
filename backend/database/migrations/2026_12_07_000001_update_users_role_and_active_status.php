<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (!Schema::hasColumn('users', 'is_active')) {
                $table->boolean('is_active')->default(true)->after('role');
            }
            $table->string('role', 50)->default('user')->change();
        });

        // Migrasi data role lama secara aman tanpa menghapus akun
        DB::table('users')
            ->whereIn('role', ['mahasiswa', 'dosen', 'staff', 'staf', ''])
            ->orWhereNull('role')
            ->update(['role' => 'user']);

        DB::table('users')
            ->whereIn('role', ['satpam', 'officer'])
            ->update(['role' => 'petugas']);

        DB::table('users')
            ->whereIn('role', ['superadmin'])
            ->update(['role' => 'admin']);
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            if (Schema::hasColumn('users', 'is_active')) {
                $table->dropColumn('is_active');
            }
            $table->string('role', 50)->default('mahasiswa')->change();
        });
    }
};
