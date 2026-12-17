<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\Claim;
use App\Models\FoundReport;
use App\Models\Item;
use App\Models\ItemImage;
use App\Models\Location;
use App\Models\Notification;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        // 1. Seed Master Categories & Locations (aman untuk semua lingkungan)
        Category::firstOrCreate(['slug' => 'semua'], ['name' => 'Semua', 'icon' => 'grid']);
        $catElektronik = Category::firstOrCreate(['slug' => 'elektronik'], ['name' => 'Elektronik', 'icon' => 'laptop']);
        Category::firstOrCreate(['slug' => 'tas'], ['name' => 'Tas', 'icon' => 'backpack']);
        $catAksesoris = Category::firstOrCreate(['slug' => 'aksesoris'], ['name' => 'Aksesoris', 'icon' => 'watch']);
        $catLainnya = Category::firstOrCreate(['slug' => 'lainnya'], ['name' => 'Lainnya', 'icon' => 'more']);

        $locPerpus = Location::firstOrCreate(['name' => 'Perpustakaan'], ['campus_zone' => 'Zona Akademik Lantai 2']);
        $locGedungA = Location::firstOrCreate(['name' => 'Gedung A'], ['campus_zone' => 'Ruang Kuliah Teori']);
        $locGedungB = Location::firstOrCreate(['name' => 'Gedung B'], ['campus_zone' => 'Laboratorium Komputer']);
        $locKantin = Location::firstOrCreate(['name' => 'Kantin Pusat'], ['campus_zone' => 'Fasilitas Umum']);

        // Jangan membuat akun contoh atau data contoh di lingkungan produksi
        if (app()->environment('production')) {
            $this->command?->warn('Data & akun contoh dilewati pada APP_ENV=production. Gunakan php artisan findit:account.');
            return;
        }

        $demoPassword = env('SEED_DEMO_PASSWORD');
        if (!is_string($demoPassword) || strlen($demoPassword) < 8) {
            $this->command?->warn('Setel SEED_DEMO_PASSWORD di .env jika ingin membuat akun contoh lokal.');
            return;
        }

        $zella = User::firstOrCreate(
            ['email' => 'zella@example.com'],
            [
                'name' => 'Zella Aurelia',
                'password' => Hash::make($demoPassword),
                'phone_number' => '081234567890',
                'avatar' => 'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=200',
                'role' => User::ROLE_USER,
                'is_active' => true,
            ]
        );

        $nadia = User::firstOrCreate(
            ['email' => 'nadia@example.com'],
            [
                'name' => 'Nadia Putri',
                'password' => Hash::make($demoPassword),
                'phone_number' => '081298765432',
                'avatar' => 'https://images.unsplash.com/photo-1438761681033-6461ffad8d80?w=200',
                'role' => User::ROLE_USER,
                'is_active' => true,
            ]
        );

        $budi = User::firstOrCreate(
            ['email' => 'budi@example.com'],
            [
                'name' => 'Budi Santoso',
                'password' => Hash::make($demoPassword),
                'phone_number' => '085712345678',
                'avatar' => 'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?w=200',
                'role' => User::ROLE_USER,
                'is_active' => true,
            ]
        );

        $this->call(RoleAccountSeeder::class);
        $petugas = User::where('role', User::ROLE_PETUGAS)->first();

        if (Item::count() > 0) {
            return;
        }

        $dompet = Item::create([
            'user_id' => $nadia->id,
            'category_id' => $catAksesoris->id,
            'location_id' => $locPerpus->id,
            'type' => Item::TYPE_HILANG,
            'title' => 'Dompet Hitam',
            'description' => 'Dompet hitam polos dengan slot kartu di bagian dalam.',
            'specific_location' => 'Meja baca perpustakaan lantai 2',
            'incident_date' => '2026-10-20',
            'status' => Item::STATUS_AKTIF,
        ]);

        ItemImage::create([
            'item_id' => $dompet->id,
            'image_path' => 'https://images.unsplash.com/photo-1627123424574-724758594e93?w=600',
            'is_primary' => true,
        ]);

        $headphone = Item::create([
            'user_id' => $zella->id,
            'assigned_officer_id' => $petugas?->id,
            'is_entrusted' => $petugas !== null,
            'category_id' => $catElektronik->id,
            'location_id' => $locGedungA->id,
            'type' => Item::TYPE_DITEMUKAN,
            'title' => 'Headphone Sony',
            'description' => 'Headphone wireless Sony warna hitam tertinggal di kursi baris belakang ruang A.201.',
            'specific_location' => 'Ruang Kelas A.201 Gedung A',
            'incident_date' => '2026-10-19',
            'status' => Item::STATUS_TERVERIFIKASI,
        ]);

        ItemImage::create([
            'item_id' => $headphone->id,
            'image_path' => 'https://images.unsplash.com/photo-1505740420928-5e560c06d30e?w=600',
            'is_primary' => true,
        ]);

        $botol = Item::create([
            'user_id' => $zella->id,
            'category_id' => $catLainnya->id,
            'location_id' => $locKantin->id,
            'type' => Item::TYPE_HILANG,
            'title' => 'Botol Minum',
            'description' => 'Botol minum tumbler warna pink pastel merk Lock&Lock tertinggal di meja kasir.',
            'specific_location' => 'Meja Kasir Kantin Pusat',
            'incident_date' => '2026-10-18',
            'status' => Item::STATUS_DITUTUP,
            'closed_at' => now()->subDays(1),
            'closed_by' => $zella->id,
        ]);

        ItemImage::create([
            'item_id' => $botol->id,
            'image_path' => 'https://images.unsplash.com/photo-1602143407151-7111542de6e8?w=600',
            'is_primary' => true,
        ]);

        $topi = Item::create([
            'user_id' => $budi->id,
            'category_id' => $catAksesoris->id,
            'location_id' => $locGedungB->id,
            'type' => Item::TYPE_DITEMUKAN,
            'title' => 'Topi Baseball',
            'description' => 'Topi baseball warna navy dengan bordir inisial R di bagian depan.',
            'specific_location' => 'Depan Lab Komputer 1',
            'incident_date' => '2026-10-17',
            'status' => Item::STATUS_AKTIF,
        ]);

        ItemImage::create([
            'item_id' => $topi->id,
            'image_path' => 'https://images.unsplash.com/photo-1588850561407-ed78c282e89b?w=600',
            'is_primary' => true,
        ]);

        FoundReport::create([
            'item_id' => $dompet->id,
            'finder_id' => $budi->id,
            'found_location' => 'Pos Satpam Gerbang Utama',
            'found_date' => '2026-10-20',
            'description' => 'Saya menemukan dompet hitam polos di meja baca Lt. 2, ada kartu flazz biru di slot depan.',
            'status' => FoundReport::STATUS_MENUNGGU,
        ]);

        Claim::create([
            'item_id' => $headphone->id,
            'user_id' => $budi->id,
            'proof_description' => 'Nomor seri headphone berakhiran 8891, bluetooth device name "Sony-WH-Budi".',
            'status' => Claim::STATUS_DISETUJUI,
            'notes' => 'Bukti bluetooth cocok, silakan ambil di Pos Satpam.',
        ]);

        Notification::create([
            'user_id' => $zella->id,
            'title' => 'Informasi',
            'message' => 'Selamat datang di FindIt Campus!',
            'type' => 'system_info',
            'is_read' => false,
        ]);
    }
}
