<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('found_reports')) {
            Schema::create('found_reports', function (Blueprint $table) {
                $table->id();
                $table->foreignId('item_id')->constrained('items')->cascadeOnDelete();
                $table->foreignId('finder_id')->constrained('users')->cascadeOnDelete();
                $table->string('found_location', 255);
                $table->date('found_date');
                $table->text('description');
                $table->string('proof_image')->nullable();
                $table->string('status', 30)->default('menunggu'); // menunggu, disetujui, ditolak, dibatalkan
                $table->text('notes')->nullable();
                $table->timestamps();
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('found_reports');
    }
};
