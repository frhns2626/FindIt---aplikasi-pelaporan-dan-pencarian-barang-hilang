<?php

use App\Services\PrivateProofMigration;
use Illuminate\Database\Migrations\Migration;

return new class extends Migration
{
    public function up(): void
    {
        app(PrivateProofMigration::class)->run();
    }

    public function down(): void
    {
        // Bukti privat tidak dikembalikan ke disk publik.
    }
};
