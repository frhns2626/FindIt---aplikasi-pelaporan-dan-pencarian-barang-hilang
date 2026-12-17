<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class RoleAccountSeeder extends Seeder
{
    public function run(): void
    {
        if (app()->environment('production')) {
            $this->command?->warn('RoleAccountSeeder dilewati di lingkungan produksi. Gunakan php artisan findit:account untuk membuat admin/petugas.');
            return;
        }

        $adminPassword = env('SEED_ADMIN_PASSWORD');
        $petugasPassword = env('SEED_PETUGAS_PASSWORD');

        if (!is_string($adminPassword) || strlen($adminPassword) < 8 || !is_string($petugasPassword) || strlen($petugasPassword) < 8) {
            $this->command?->warn('Setel SEED_ADMIN_PASSWORD & SEED_PETUGAS_PASSWORD di .env (minimal 8 karakter) atau gunakan php artisan findit:account.');
            return;
        }

        User::firstOrCreate(
            ['email' => 'petugas@findit.ac.id'],
            [
                'name' => 'Petugas Kampus',
                'password' => Hash::make($petugasPassword),
                'phone_number' => '081345678901',
                'avatar' => 'https://ui-avatars.com/api/?name=Petugas+Kampus&background=0D9488&color=fff',
                'role' => User::ROLE_PETUGAS,
                'is_active' => true,
            ]
        );

        User::firstOrCreate(
            ['email' => 'admin@findit.ac.id'],
            [
                'name' => 'Administrator FindIt',
                'password' => Hash::make($adminPassword),
                'phone_number' => '081122334455',
                'avatar' => 'https://ui-avatars.com/api/?name=Admin+FindIt&background=0F766E&color=fff',
                'role' => User::ROLE_ADMIN,
                'is_active' => true,
            ]
        );
    }
}
