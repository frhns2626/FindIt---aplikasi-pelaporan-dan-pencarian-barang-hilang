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
            $table->string('account_status', 20)->default('active')->index();
            $table->string('status_reason', 500)->nullable();
        });
        DB::table('users')->where('is_active', false)->update(['account_status' => 'pending']);
        foreach (['claims', 'found_reports'] as $name) {
            Schema::table($name, function (Blueprint $table) {
                $table->foreignId('decided_by')->nullable()->constrained('users')->nullOnDelete();
                $table->timestamp('decided_at')->nullable();
                $table->index(['item_id', 'status']);
            });
        }
        Schema::table('items', function (Blueprint $table) {
            $table->index(['is_flagged', 'type', 'created_at']);
        });
        Schema::table('notifications', function (Blueprint $table) {
            $table->index(['user_id', 'is_read', 'created_at']);
        });
        Schema::create('audit_logs', function (Blueprint $table) {
            $table->id();
            $table->string('event', 80)->index();
            $table->foreignId('actor_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('actor_name');
            $table->string('subject_type');
            $table->unsignedBigInteger('subject_id');
            $table->json('metadata')->nullable();
            $table->timestamps();
            $table->index(['subject_type', 'subject_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('audit_logs');
        // MySQL may replace implicit FK indexes with the new composite indexes.
        // Restore a single-column index before removing those composite indexes.
        if (DB::connection()->getDriverName() === 'mysql') {
            foreach (['notifications' => 'user_id', 'claims' => 'item_id', 'found_reports' => 'item_id'] as $name => $column) {
                $index = $name.'_'.$column.'_foreign';
                if (! Schema::hasIndex($name, $index)) {
                    Schema::table($name, fn (Blueprint $table) => $table->index($column, $index));
                }
            }
        }
        Schema::table('notifications', fn (Blueprint $table) => $table->dropIndex(['user_id', 'is_read', 'created_at']));
        Schema::table('items', fn (Blueprint $table) => $table->dropIndex(['is_flagged', 'type', 'created_at']));
        foreach (['claims', 'found_reports'] as $name) {
            Schema::table($name, function (Blueprint $table) {
                $table->dropConstrainedForeignId('decided_by');
                $table->dropColumn('decided_at');
                $table->dropIndex(['item_id', 'status']);
            });
        }
        Schema::table('users', function (Blueprint $table) {
            $table->dropIndex(['account_status']);
            $table->dropColumn(['account_status', 'status_reason']);
        });
    }
};
