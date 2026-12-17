<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Claim;
use App\Models\Item;
use App\Models\Location;
use App\Models\Notification;
use App\Models\User;
use Database\Seeders\RoleAccountSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class FindItSecurityAndFlowTest extends TestCase
{
    use RefreshDatabase;

    private Category $category;

    private Location $location;

    protected function setUp(): void
    {
        parent::setUp();

        $this->category = Category::create([
            'name' => 'Elektronik',
            'slug' => 'elektronik',
            'icon' => 'laptop',
        ]);

        $this->location = Location::create([
            'name' => 'Perpustakaan',
            'campus_zone' => 'Lantai 2',
        ]);
    }

    public function test_wrong_password_rejected_and_public_register_always_forces_user_role(): void
    {
        $user = User::create([
            'name' => 'Zella',
            'email' => 'zella@example.com',
            'password' => Hash::make('password123'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        // Password salah ditolak
        $this->postJson('/api/login', [
            'email' => $user->email,
            'password' => 'salah-banget',
        ])->assertStatus(422);

        // Registrasi publik mencoba menyisipkan role=admin tetap menjadi role=user,
        // email dinormalisasi lowercase, status awal nonaktif (menunggu ACC admin), dan TIDAK langsung login
        $reg = $this->postJson('/api/register', [
            'name' => '  Hacker Kampus  ',
            'email' => 'Hacker@Example.com',
            'password' => 'secret123',
            'role' => 'admin',
        ]);

        $reg->assertStatus(201)
            ->assertJsonPath('requires_approval', true)
            ->assertJsonPath('data.token', null)
            ->assertJsonPath('data.user.role', 'user')
            ->assertJsonPath('data.user.email', 'hacker@example.com')
            ->assertJsonPath('data.user.is_active', false);

        // Registrasi ulang dengan email yang sama (case berbeda) ditolak 422
        $this->postJson('/api/register', [
            'name' => 'Duplicate',
            'email' => 'HACKER@example.com',
            'password' => 'secret123',
        ])->assertStatus(422);

        $this->assertDatabaseHas('users', [
            'email' => 'hacker@example.com',
            'role' => 'user',
            'is_active' => false,
        ]);

        // Belum disetujui admin: login ditolak (403)
        $this->postJson('/api/login', [
            'email' => 'hacker@example.com',
            'password' => 'secret123',
        ])->assertStatus(403);

        // Admin menyetujui akun via dashboard web
        $admin = User::create([
            'name' => 'Admin Approver',
            'email' => 'approver@findit.ac.id',
            'password' => Hash::make('StrongAdmin#1'),
            'role' => User::ROLE_ADMIN,
            'is_active' => true,
        ]);
        $newUser = User::where('email', 'hacker@example.com')->firstOrFail();

        $this->actingAs($admin)
            ->patch("/admin/users/{$newUser->id}/toggle-active")
            ->assertRedirect();

        $this->assertDatabaseHas('users', [
            'id' => $newUser->id,
            'is_active' => true,
        ]);

        // Setelah disetujui admin: login berhasil (200) dan mendapat token Sanctum
        $this->postJson('/api/login', [
            'email' => 'hacker@example.com',
            'password' => 'secret123',
        ])->assertStatus(200)
            ->assertJsonPath('data.user.email', 'hacker@example.com');
    }

    public function test_non_admin_users_cannot_access_admin_dashboard_while_admin_can(): void
    {
        $regularUser = User::create([
            'name' => 'Mahasiswa',
            'email' => 'mhs@example.com',
            'password' => Hash::make('password123'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $petugas = User::create([
            'name' => 'Petugas',
            'email' => 'petugas@example.com',
            'password' => Hash::make('password123'),
            'role' => User::ROLE_PETUGAS,
            'is_active' => true,
        ]);

        $admin = User::create([
            'name' => 'Admin',
            'email' => 'admin@findit.ac.id',
            'password' => Hash::make('admin12345'),
            'role' => User::ROLE_ADMIN,
            'is_active' => true,
        ]);

        // User biasa mencoba login ke admin ditolak dan sesi tidak tersimpan sebagai admin
        $this->post('/admin/login', [
            'email' => $regularUser->email,
            'password' => 'password123',
        ])->assertSessionHasErrors('email');
        $this->assertGuest();

        // Akses langsung URL admin oleh user / petugas mengembalikan 403
        $this->actingAs($regularUser)->get('/admin')->assertStatus(403);
        $this->actingAs($petugas)->get('/admin/users')->assertStatus(403);

        // Admin bisa mengakses dashboard dan mengubah role menjadi petugas
        $this->actingAs($admin)->get('/admin')->assertStatus(200);
        $this->actingAs($admin)
            ->patch("/admin/users/{$regularUser->id}/role", ['role' => 'petugas'])
            ->assertRedirect();

        $this->assertDatabaseHas('users', [
            'id' => $regularUser->id,
            'role' => 'petugas',
        ]);
    }

    public function test_petugas_cannot_handle_unassigned_reports_and_stranger_cannot_edit_item(): void
    {
        $owner = User::create([
            'name' => 'Pembuat Laporan',
            'email' => 'owner@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081234567890',
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $stranger = User::create([
            'name' => 'Orang Lain',
            'email' => 'stranger@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081234567890',
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $petugasA = User::create([
            'name' => 'Petugas A',
            'email' => 'petugasa@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081234567890',
            'role' => User::ROLE_PETUGAS,
            'is_active' => true,
        ]);

        $petugasB = User::create([
            'name' => 'Petugas B',
            'email' => 'petugasb@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081234567890',
            'role' => User::ROLE_PETUGAS,
            'is_active' => true,
        ]);

        // Laporan dibuat owner, ditugaskan ke Petugas A saja
        $item = Item::create([
            'user_id' => $owner->id,
            'assigned_officer_id' => $petugasA->id,
            'is_entrusted' => true,
            'category_id' => $this->category->id,
            'location_id' => $this->location->id,
            'type' => Item::TYPE_DITEMUKAN,
            'title' => 'Laptop Asus',
            'incident_date' => '2026-10-20',
            'status' => Item::STATUS_AKTIF,
        ]);

        $claim = Claim::create([
            'item_id' => $item->id,
            'user_id' => $stranger->id,
            'proof_description' => 'Wallpaper gambar gunung',
            'status' => Claim::STATUS_MENUNGGU,
        ]);

        // Orang lain tidak bisa edit laporan
        $this->actingAs($stranger, 'sanctum')
            ->putJson("/api/items/{$item->id}", ['title' => 'Diubah Hacker'])
            ->assertStatus(403);

        // Petugas B (tidak ditugaskan) tidak bisa memutuskan klaim atau menutup laporan
        $this->actingAs($petugasB, 'sanctum')
            ->patchJson("/api/claims/{$claim->id}/status", ['status' => 'disetujui'])
            ->assertStatus(403);

        $this->actingAs($petugasB, 'sanctum')
            ->postJson("/api/items/{$item->id}/close")
            ->assertStatus(403);

        // Petugas A (yang ditugaskan) berhak menyetujui klaim
        $this->actingAs($petugasA, 'sanctum')
            ->patchJson("/api/claims/{$claim->id}/status", ['status' => 'disetujui'])
            ->assertStatus(200);
    }

    public function test_double_claims_cannot_both_be_approved_and_contact_proof_protected_until_approved(): void
    {
        Storage::fake('local');

        $finderOwner = User::create([
            'name' => 'Penemu Barang',
            'email' => 'penemu@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081211112222',
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $claimant1 = User::create([
            'name' => 'Pengklaim 1',
            'email' => 'klaim1@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081333334444',
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $claimant2 = User::create([
            'name' => 'Pengklaim 2',
            'email' => 'klaim2@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081455556666',
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $outsider = User::create([
            'name' => 'Outsider',
            'email' => 'outsider@example.com',
            'password' => Hash::make('password123'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $item = Item::create([
            'user_id' => $finderOwner->id,
            'category_id' => $this->category->id,
            'location_id' => $this->location->id,
            'type' => Item::TYPE_DITEMUKAN,
            'title' => 'Headphone Sony',
            'incident_date' => '2026-10-20',
            'status' => Item::STATUS_AKTIF,
        ]);

        // Klaim 1 dengan file bukti privat
        $proofFile = UploadedFile::fake()->image('ktm.jpg');
        $res1 = $this->actingAs($claimant1, 'sanctum')
            ->postJson("/api/items/{$item->id}/claims", [
                'proof_description' => 'Serial 8891 dan nama Bluetooth Sony-Budi',
                'proof_image' => $proofFile,
            ]);
        $res1->assertStatus(201);
        $claim1Id = $res1->json('data.id');

        // Klaim 2 oleh user lain
        $res2 = $this->actingAs($claimant2, 'sanctum')
            ->postJson("/api/items/{$item->id}/claims", [
                'proof_description' => 'Headphone hitam polos',
            ]);
        $res2->assertStatus(201);
        $claim2Id = $res2->json('data.id');

        // Status item tetap 'aktif' (tidak mencampur "ada klaim masuk" dengan "disetujui")
        $this->assertEquals(Item::STATUS_AKTIF, $item->fresh()->status);

        // Sebelum persetujuan: kontak WhatsApp tidak bocor pada endpoint publik/detail
        $detailBefore = $this->actingAs($claimant1, 'sanctum')
            ->getJson("/api/items/{$item->id}")
            ->assertStatus(200);
        $this->assertNull($detailBefore->json('data.reporter.phone_number'));

        // Outsider tidak boleh mengintip file bukti klaim privat
        $this->actingAs($outsider, 'sanctum')
            ->get("/api/claims/{$claim1Id}/proof-image")
            ->assertStatus(403);

        // Penemu menyetujui Klaim 1
        $this->actingAs($finderOwner, 'sanctum')
            ->patchJson("/api/claims/{$claim1Id}/status", [
                'status' => 'disetujui',
                'notes' => 'Cocok',
            ])->assertStatus(200);

        // Item menjadi 'terverifikasi', BUKAN langsung 'ditutup'!
        $this->assertEquals(Item::STATUS_TERVERIFIKASI, $item->fresh()->status);

        // Klaim 2 otomatis ditolak & tidak bisa ikut disetujui (anti double-approval)
        $this->assertDatabaseHas('claims', [
            'id' => $claim2Id,
            'status' => Claim::STATUS_DITOLAK,
        ]);
        $this->actingAs($finderOwner, 'sanctum')
            ->patchJson("/api/claims/{$claim2Id}/status", ['status' => 'disetujui'])
            ->assertStatus(422);

        // Setelah persetujuan: HANYA pihak terkait (claimant1) yang melihat nomor kontak; outsider tetap NULL
        $detailClaimant1 = $this->actingAs($claimant1, 'sanctum')
            ->getJson("/api/items/{$item->id}")
            ->assertStatus(200);
        $this->assertEquals('081211112222', $detailClaimant1->json('data.reporter.phone_number'));

        $detailOutsider = $this->actingAs($outsider, 'sanctum')
            ->getJson("/api/items/{$item->id}")
            ->assertStatus(200);
        $this->assertNull($detailOutsider->json('data.reporter.phone_number'));

        // Setelah serah terima fisik selesai, penemu menutup laporan
        $this->actingAs($finderOwner, 'sanctum')
            ->postJson("/api/items/{$item->id}/close")
            ->assertStatus(200);

        $this->assertEquals(Item::STATUS_DITUTUP, $item->fresh()->status);
    }

    public function test_lost_item_found_report_flow_and_verification(): void
    {
        $owner = User::create([
            'name' => 'Pemilik Dompet',
            'email' => 'pemilik@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081299990000',
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $finder = User::create([
            'name' => 'Penemu Dompet',
            'email' => 'penemudompet@example.com',
            'password' => Hash::make('password123'),
            'phone_number' => '081277778888',
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $lostItem = Item::create([
            'user_id' => $owner->id,
            'category_id' => $this->category->id,
            'location_id' => $this->location->id,
            'type' => Item::TYPE_HILANG,
            'title' => 'Dompet Hitam',
            'incident_date' => '2026-10-20',
            'status' => Item::STATUS_AKTIF,
        ]);

        // Penemu mengirim "Saya Menemukan Barang Ini"
        $foundRes = $this->actingAs($finder, 'sanctum')
            ->postJson("/api/items/{$lostItem->id}/found-reports", [
                'found_location' => 'Meja Baca Lt. 2',
                'found_date' => '2026-10-20',
                'description' => 'Dompet hitam berisi kartu flazz biru',
            ])->assertStatus(201);

        $foundId = $foundRes->json('data.id');

        // Kontak belum terbuka sebelum pemilik mengonfirmasi
        $before = $this->actingAs($finder, 'sanctum')
            ->getJson("/api/items/{$lostItem->id}");
        $this->assertNull($before->json('data.reporter.phone_number'));

        // Pemilik mengonfirmasi temuan cocok
        $this->actingAs($owner, 'sanctum')
            ->patchJson("/api/found-reports/{$foundId}/status", [
                'status' => 'disetujui',
                'notes' => 'Benar dompet saya',
            ])->assertStatus(200);

        $this->assertEquals(Item::STATUS_TERVERIFIKASI, $lostItem->fresh()->status);

        // Kontak WhatsApp terbuka untuk kedua pihak setelah konfirmasi
        $after = $this->actingAs($finder, 'sanctum')
            ->getJson("/api/items/{$lostItem->id}");
        $this->assertEquals('081299990000', $after->json('data.reporter.phone_number'));
    }

    public function test_role_account_seeder_never_runs_in_production_and_provision_command_works(): void
    {
        $originalEnv = $this->app['env'];
        $this->app['env'] = 'production';

        try {
            (new RoleAccountSeeder)->run();
            $this->assertDatabaseMissing('users', ['email' => 'admin@findit.ac.id']);
            $this->assertDatabaseMissing('users', ['email' => 'petugas@findit.ac.id']);
        } finally {
            $this->app['env'] = $originalEnv;
        }

        $this->artisan('findit:account', [
            'email' => 'real.admin@findit.ac.id',
            '--name' => 'Real Admin',
            '--role' => 'admin',
            '--password' => 'StrongAdmin#2026!',
        ])->assertExitCode(0);

        $this->assertDatabaseHas('users', [
            'email' => 'real.admin@findit.ac.id',
            'role' => User::ROLE_ADMIN,
        ]);
    }

    public function test_legacy_public_claim_proof_is_moved_to_private_disk_and_removed_from_public(): void
    {
        Storage::fake('public');
        Storage::fake('local');

        $owner = User::create([
            'name' => 'Penemu',
            'email' => 'penemu2@example.com',
            'password' => Hash::make('StrongPass#1'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $claimant = User::create([
            'name' => 'Pengklaim',
            'email' => 'klaim3@example.com',
            'password' => Hash::make('StrongPass#2'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $outsider = User::create([
            'name' => 'Outsider',
            'email' => 'out2@example.com',
            'password' => Hash::make('StrongPass#3'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $item = Item::create([
            'user_id' => $owner->id,
            'category_id' => $this->category->id,
            'location_id' => $this->location->id,
            'type' => Item::TYPE_DITEMUKAN,
            'title' => 'Dompet Kulit',
            'incident_date' => '2026-10-21',
            'status' => Item::STATUS_AKTIF,
        ]);

        // Simulasikan foto feed di disk public (tetap publik) & bukti klaim lama di disk public
        Storage::disk('public')->put('items/feed_wallet.jpg', 'public-item-photo');
        Storage::disk('public')->put('claims/legacy_ktm.jpg', 'sensitive-ktm-bytes');

        $claim = Claim::create([
            'item_id' => $item->id,
            'user_id' => $claimant->id,
            'proof_description' => 'Foto KTM lama',
            'proof_image' => '/storage/claims/legacy_ktm.jpg',
            'status' => Claim::STATUS_MENUNGGU,
        ]);

        $migration = require base_path('database/migrations/2026_12_07_000004_migrate_legacy_claim_proofs_to_private_storage.php');
        $migration->up();

        // Bukti lama harus hilang dari public dan pindah ke disk local privat
        Storage::disk('public')->assertMissing('claims/legacy_ktm.jpg');
        Storage::disk('local')->assertExists('claims/legacy_ktm.jpg');

        // Foto barang untuk feed publik tetap aman di disk public
        Storage::disk('public')->assertExists('items/feed_wallet.jpg');

        $this->assertEquals('claims/legacy_ktm.jpg', $claim->fresh()->proof_image);

        // Hanya penanggung jawab/pengklaim yang dapat mengakses endpoint bukti; outsider ditolak 403
        $this->actingAs($outsider, 'sanctum')
            ->get("/api/claims/{$claim->id}/proof-image")
            ->assertStatus(403);

        $this->actingAs($owner, 'sanctum')
            ->get("/api/claims/{$claim->id}/proof-image")
            ->assertStatus(200);
    }

    public function test_admin_can_delete_other_users_but_cannot_delete_self_and_non_admin_blocked(): void
    {
        $admin = User::create([
            'name' => 'Admin Utama',
            'email' => 'admin.delete@findit.ac.id',
            'password' => Hash::make('StrongAdmin#1'),
            'role' => User::ROLE_ADMIN,
            'is_active' => true,
        ]);

        $targetUser = User::create([
            'name' => 'Akun Dihapus',
            'email' => 'deleted.user@findit.ac.id',
            'password' => Hash::make('StrongPass#1'),
            'role' => User::ROLE_USER,
            'is_active' => false,
        ]);
        $targetUser->createToken('mobile');

        $otherUser = User::create([
            'name' => 'User Biasa',
            'email' => 'regular.user@findit.ac.id',
            'password' => Hash::make('StrongPass#2'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        // Non-admin tidak boleh menghapus pengguna
        $this->actingAs($otherUser)
            ->delete("/admin/users/{$targetUser->id}")
            ->assertStatus(403);

        // Admin tidak boleh menghapus akunnya sendiri
        $this->actingAs($admin)
            ->delete("/admin/users/{$admin->id}")
            ->assertSessionHasErrors('user');
        $this->assertDatabaseHas('users', ['id' => $admin->id]);

        // Admin dapat menghapus akun pengguna lain beserta token-nya
        $this->actingAs($admin)
            ->delete("/admin/users/{$targetUser->id}")
            ->assertRedirect();

        $this->assertDatabaseMissing('users', ['id' => $targetUser->id]);
        $this->assertDatabaseMissing('personal_access_tokens', [
            'tokenable_type' => User::class,
            'tokenable_id' => $targetUser->id,
        ]);
    }

    public function test_user_can_change_password_and_other_tokens_are_revoked(): void
    {
        $user = User::create([
            'name' => 'Mahasiswa Password',
            'email' => 'pw.user@example.com',
            'password' => Hash::make('OldPass#123'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $oldToken = $user->createToken('old-device');
        $currentToken = $user->createToken('current-device')->plainTextToken;

        // Password saat ini salah ditolak 422
        $this->withToken($currentToken)
            ->postJson('/api/user/change-password', [
                'current_password' => 'WrongPass#1',
                'password' => 'NewPass#456',
                'password_confirmation' => 'NewPass#456',
            ])->assertStatus(422);

        // Password saat ini benar berhasil mengubah password & menghapus token lama
        $this->withToken($currentToken)
            ->postJson('/api/user/change-password', [
                'current_password' => 'OldPass#123',
                'password' => 'NewPass#456',
                'password_confirmation' => 'NewPass#456',
            ])->assertStatus(200);

        $this->assertDatabaseMissing('personal_access_tokens', [
            'id' => $oldToken->accessToken->id,
        ]);

        // Password lama tidak berlaku lagi untuk login, password baru berhasil
        $this->postJson('/api/login', [
            'email' => $user->email,
            'password' => 'OldPass#123',
        ])->assertStatus(422);

        $this->postJson('/api/login', [
            'email' => $user->email,
            'password' => 'NewPass#456',
        ])->assertStatus(200);
    }

    public function test_notifications_return_unread_count_and_mark_read_updates_it(): void
    {
        $user = User::create([
            'name' => 'Penerima Notif',
            'email' => 'notif@example.com',
            'password' => Hash::make('StrongPass#1'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $n1 = Notification::create([
            'user_id' => $user->id,
            'title' => 'Klaim Masuk',
            'message' => 'Ada klaim baru.',
            'type' => 'claim_status',
            'is_read' => false,
        ]);
        Notification::create([
            'user_id' => $user->id,
            'title' => 'Info',
            'message' => 'Selamat datang.',
            'type' => 'system_info',
            'is_read' => false,
        ]);

        $this->actingAs($user, 'sanctum')
            ->getJson('/api/notifications')
            ->assertStatus(200)
            ->assertJsonPath('unread_count', 2);

        $this->actingAs($user, 'sanctum')
            ->putJson("/api/notifications/{$n1->id}/read")
            ->assertStatus(200);

        $this->actingAs($user, 'sanctum')
            ->getJson('/api/notifications')
            ->assertStatus(200)
            ->assertJsonPath('unread_count', 1);

        $this->actingAs($user, 'sanctum')
            ->putJson('/api/notifications/read-all')
            ->assertStatus(200);

        $this->actingAs($user, 'sanctum')
            ->getJson('/api/notifications')
            ->assertStatus(200)
            ->assertJsonPath('unread_count', 0);
    }

    public function test_admin_can_inspect_item_detail_proof_and_reset_user_password(): void
    {
        Storage::fake('local');

        $admin = User::create([
            'name' => 'Admin Inspector',
            'email' => 'inspector@findit.ac.id',
            'password' => Hash::make('StrongAdmin#1'),
            'role' => User::ROLE_ADMIN,
            'is_active' => true,
        ]);

        $reporter = User::create([
            'name' => 'Pelapor',
            'email' => 'pelapor.admin@example.com',
            'password' => Hash::make('StrongPass#1'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);
        $reporter->createToken('mobile');

        $claimant = User::create([
            'name' => 'Pengklaim',
            'email' => 'pengklaim.admin@example.com',
            'password' => Hash::make('StrongPass#2'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $item = Item::create([
            'user_id' => $reporter->id,
            'category_id' => $this->category->id,
            'location_id' => $this->location->id,
            'type' => Item::TYPE_DITEMUKAN,
            'title' => 'Tas Ransel Hitam',
            'incident_date' => '2026-10-20',
            'status' => Item::STATUS_AKTIF,
        ]);

        Storage::disk('local')->put('claims/admin_check.jpg', 'proof-bytes');
        $claim = Claim::create([
            'item_id' => $item->id,
            'user_id' => $claimant->id,
            'proof_description' => 'Ada gantungan kunci biru',
            'proof_image' => 'claims/admin_check.jpg',
            'status' => Claim::STATUS_MENUNGGU,
        ]);

        // Non-admin tidak boleh mengakses detail/bukti/reset password admin
        $this->actingAs($reporter)
            ->get("/admin/items/{$item->id}")
            ->assertStatus(403);
        $this->actingAs($reporter)
            ->get("/admin/claims/{$claim->id}/proof-image")
            ->assertStatus(403);

        // Admin dapat melihat detail laporan dan bukti privatnya
        $this->actingAs($admin)
            ->get('/admin/items?search=pelapor.admin')
            ->assertStatus(200)
            ->assertSee('Tas Ransel Hitam')
            ->assertSee('Barang Ditemukan');

        $this->actingAs($admin)
            ->get('/admin/users')
            ->assertStatus(200)
            ->assertSee('Menunggu ACC');

        $this->actingAs($admin)
            ->get("/admin/items/{$item->id}")
            ->assertStatus(200)
            ->assertSee('Tas Ransel Hitam')
            ->assertSee('Ada gantungan kunci biru');

        $this->actingAs($admin)
            ->get("/admin/claims/{$claim->id}/proof-image")
            ->assertStatus(200);

        // Admin dapat mereset password pengguna lain & token lama dicabut
        $this->actingAs($admin)
            ->patch("/admin/users/{$reporter->id}/reset-password", [
                'password' => 'ResetPass#99',
            ])->assertRedirect();

        $this->assertDatabaseMissing('personal_access_tokens', [
            'tokenable_type' => User::class,
            'tokenable_id' => $reporter->id,
        ]);

        $this->postJson('/api/login', [
            'email' => $reporter->email,
            'password' => 'ResetPass#99',
        ])->assertStatus(200);
    }

    public function test_assigned_officer_cannot_claim_own_assigned_item_and_deactivation_revokes_tokens(): void
    {
        $admin = User::create([
            'name' => 'Admin Edge',
            'email' => 'admin.edge@findit.ac.id',
            'password' => Hash::make('StrongAdmin#1'),
            'role' => User::ROLE_ADMIN,
            'is_active' => true,
        ]);

        $reporter = User::create([
            'name' => 'Pelapor Awal',
            'email' => 'reporter.edge@example.com',
            'password' => Hash::make('StrongPass#1'),
            'role' => User::ROLE_USER,
            'is_active' => true,
        ]);

        $officer = User::create([
            'name' => 'Petugas Ditugaskan',
            'email' => 'officer.edge@findit.ac.id',
            'password' => Hash::make('StrongPass#2'),
            'role' => User::ROLE_PETUGAS,
            'is_active' => true,
        ]);
        $officer->createToken('officer-mobile');

        $foundItem = Item::create([
            'user_id' => $reporter->id,
            'assigned_officer_id' => $officer->id,
            'is_entrusted' => true,
            'category_id' => $this->category->id,
            'location_id' => $this->location->id,
            'type' => Item::TYPE_DITEMUKAN,
            'title' => 'Kamera Canon',
            'incident_date' => '2026-10-20',
            'status' => Item::STATUS_AKTIF,
        ]);

        // Petugas yang ditugaskan tidak boleh mengklaim barang yang dikelolanya sendiri
        $this->actingAs($officer, 'sanctum')
            ->postJson("/api/items/{$foundItem->id}/claims", [
                'proof_description' => 'Saya petugas pengelola yang klaim sendiri',
            ])->assertStatus(403);

        // Nonaktifkan akun oleh Admin otomatis mencabut token Sanctum yang aktif
        $this->actingAs($admin)
            ->patch("/admin/users/{$officer->id}/toggle-active")
            ->assertRedirect();

        $this->assertDatabaseHas('users', [
            'id' => $officer->id,
            'is_active' => false,
        ]);
        $this->assertDatabaseMissing('personal_access_tokens', [
            'tokenable_type' => User::class,
            'tokenable_id' => $officer->id,
        ]);
    }
}
