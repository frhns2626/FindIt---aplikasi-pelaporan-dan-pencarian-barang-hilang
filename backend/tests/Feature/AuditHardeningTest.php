<?php

namespace Tests\Feature;

use App\Models\AuditLog;
use App\Models\Category;
use App\Models\Claim;
use App\Models\Item;
use App\Models\ItemImage;
use App\Models\Location;
use App\Models\Notification;
use App\Models\User;
use App\Services\PrivateProofMigration;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Filesystem\FilesystemAdapter;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Notification as NotificationFacade;
use Illuminate\Support\Facades\Storage;
use Mockery;
use RuntimeException;
use Tests\TestCase;

class AuditHardeningTest extends TestCase
{
    use RefreshDatabase;

    private function user(string $role = 'user'): User
    {
        return User::factory()->create(['role' => $role, 'is_active' => true, 'phone_number' => '081234567890']);
    }

    private function item(User $owner, array $extra = []): Item
    {
        $category = Category::firstOrCreate(['slug' => 'elektronik'], ['name' => 'Elektronik']);
        $location = Location::firstOrCreate(['name' => 'Perpustakaan']);

        return Item::create(array_merge([
            'user_id' => $owner->id, 'category_id' => $category->id, 'location_id' => $location->id,
            'title' => 'Laptop', 'type' => 'ditemukan', 'status' => 'aktif', 'incident_date' => today()->subDay(),
        ], $extra));
    }

    private function claim(Item $item, User $user, string $status = 'menunggu'): Claim
    {
        return Claim::create(['item_id' => $item->id, 'user_id' => $user->id, 'proof_description' => 'Serial rahasia 12345', 'status' => $status]);
    }

    public function test_admin_login_is_throttled_and_email_is_normalized(): void
    {
        $admin = $this->user('admin');
        for ($i = 0; $i < 5; $i++) {
            $this->post('/admin/login', ['email' => strtoupper($admin->email), 'password' => 'wrong'])->assertRedirect();
        }
        $this->post('/admin/login', ['email' => $admin->email, 'password' => 'password'])->assertStatus(429);
    }

    public function test_failed_private_copy_preserves_original_and_database_reference(): void
    {
        Storage::fake('public');
        $item = $this->item($this->user());
        $claim = $this->claim($item, $this->user());
        $claim->update(['proof_image' => '/storage/claims/proof.jpg']);
        Storage::disk('public')->put('claims/proof.jpg', 'only existing proof');
        $disk = Mockery::mock(FilesystemAdapter::class);
        $disk->shouldReceive('exists')->with('claims/proof.jpg')->andReturn(false);
        $disk->shouldReceive('writeStream')->once()->andReturn(false);
        Storage::set('local', $disk);
        try {
            app(PrivateProofMigration::class)->run();
            $this->fail('Migration must stop on a failed copy.');
        } catch (RuntimeException $e) {
            $this->assertStringContainsString('Gagal menyalin', $e->getMessage());
        }
        Storage::disk('public')->assertExists('claims/proof.jpg');
        $this->assertSame('/storage/claims/proof.jpg', $claim->fresh()->proof_image);
    }

    public function test_mismatched_private_copy_never_removes_public_original(): void
    {
        Storage::fake('public');
        Storage::fake('local');
        $claim = $this->claim($this->item($this->user()), $this->user());
        $claim->update(['proof_image' => '/storage/claims/proof.jpg']);
        Storage::disk('public')->put('claims/proof.jpg', 'original');
        Storage::disk('local')->put('claims/proof.jpg', 'corrupt');
        try {
            app(PrivateProofMigration::class)->run();
            $this->fail('Checksums must be verified before removing the original.');
        } catch (RuntimeException $e) {
            $this->assertStringContainsString('Checksum', $e->getMessage());
        }
        Storage::disk('public')->assertExists('claims/proof.jpg');
    }

    public function test_password_spaces_survive_change_and_login_and_tokens_expire(): void
    {
        $user = $this->user();
        $token = $user->createToken('old-session')->plainTextToken;
        $this->withToken($token)->postJson('/api/user/change-password', [
            'current_password' => 'password', 'password' => ' NewPassword123 ', 'password_confirmation' => ' NewPassword123 ',
        ])->assertOk();
        $this->postJson('/api/login', ['email' => $user->email, 'password' => ' NewPassword123 '])->assertOk();
        $this->assertTrue(Hash::check(' NewPassword123 ', $user->fresh()->password));
        $this->assertNotNull($user->tokens()->latest('id')->first()->expires_at);
    }

    public function test_verified_handoff_prevents_deleting_claimant_or_report_owner(): void
    {
        $admin = $this->user('admin');
        $owner = $this->user();
        $claimant = $this->user();
        $item = $this->item($owner, ['status' => 'terverifikasi']);
        $claim = $this->claim($item, $claimant, 'disetujui');
        $this->actingAs($admin)->delete("/admin/users/{$claimant->id}")->assertSessionHasErrors('user');
        $this->delete("/admin/users/{$owner->id}")->assertSessionHasErrors('user');
        $this->assertDatabaseHas('claims', ['id' => $claim->id, 'status' => 'disetujui']);
        $this->assertDatabaseHas('items', ['id' => $item->id, 'status' => 'terverifikasi']);
    }

    public function test_deleting_item_cleans_public_and_private_media_after_commit(): void
    {
        Storage::fake('public');
        Storage::fake('local');
        $owner = $this->user();
        $item = $this->item($owner);
        Storage::disk('public')->put('items/report.jpg', 'photo');
        Storage::disk('local')->put('claims/proof.jpg', 'proof');
        ItemImage::create(['item_id' => $item->id, 'image_path' => '/storage/items/report.jpg', 'is_primary' => true]);
        $this->claim($item, $this->user())->update(['proof_image' => 'claims/proof.jpg']);
        $this->actingAs($owner, 'sanctum')->deleteJson("/api/items/{$item->id}")->assertOk();
        Storage::disk('public')->assertMissing('items/report.jpg');
        Storage::disk('local')->assertMissing('claims/proof.jpg');
    }

    public function test_rollback_preserves_media_and_replacing_avatar_removes_old_file(): void
    {
        Storage::fake('public');
        $owner = $this->user();
        $item = $this->item($owner);
        Storage::disk('public')->put('items/rollback.jpg', 'photo');
        ItemImage::create(['item_id' => $item->id, 'image_path' => '/storage/items/rollback.jpg', 'is_primary' => true]);
        DB::beginTransaction();
        $item->delete();
        DB::rollBack();
        Storage::disk('public')->assertExists('items/rollback.jpg');
        $this->assertDatabaseHas('items', ['id' => $item->id]);
        Storage::disk('public')->put('avatars/old.jpg', 'old avatar');
        $owner->update(['avatar' => '/storage/avatars/old.jpg']);
        $this->actingAs($owner, 'sanctum')->postJson('/api/user/profile', ['avatar' => UploadedFile::fake()->image('new.jpg')])->assertOk();
        Storage::disk('public')->assertMissing('avatars/old.jpg');
        $this->getJson('/api/user')->assertJsonPath('data.avatar', $owner->fresh()->avatar);
        $this->assertStringStartsWith('http', $owner->fresh()->avatar);
    }

    public function test_demoting_or_suspending_officer_releases_assignments_and_rejects_inactive_assignment(): void
    {
        $admin = $this->user('admin');
        $owner = $this->user();
        $officer = $this->user('petugas');
        $item = $this->item($owner, ['assigned_officer_id' => $officer->id, 'is_entrusted' => true]);
        $this->actingAs($admin)->patch("/admin/users/{$officer->id}/role", ['role' => 'user'])->assertRedirect();
        $this->assertNull($item->fresh()->assigned_officer_id);
        $this->assertSame($owner->id, $item->fresh()->handler()->id);
        $officer->update(['role' => 'petugas', 'is_active' => false]);
        $this->post("/admin/items/{$item->id}/assign-officer", ['assigned_officer_id' => $officer->id])->assertSessionHasErrors('assigned_officer_id');
    }

    public function test_flagged_submissions_and_missing_handoff_contacts_cannot_be_approved(): void
    {
        $owner = $this->user();
        $claimant = $this->user();
        $item = $this->item($owner, ['is_flagged' => true]);
        $claim = $this->claim($item, $claimant);
        $this->actingAs($owner, 'sanctum')->patchJson("/api/claims/{$claim->id}/status", ['status' => 'disetujui'])->assertUnprocessable();
        $item->update(['is_flagged' => false]);
        $claimant->update(['phone_number' => null]);
        $this->patchJson("/api/claims/{$claim->id}/status", ['status' => 'disetujui'])->assertUnprocessable()->assertJsonValidationErrors('phone_number');
        $claimant->update(['phone_number' => '081234567890']);
        $this->patchJson("/api/claims/{$claim->id}/status", ['status' => 'disetujui'])->assertOk();
        $this->assertDatabaseHas('claims', ['id' => $claim->id, 'decided_by' => $owner->id]);
        $this->assertDatabaseHas('audit_logs', ['event' => 'claim.decided', 'actor_id' => $owner->id]);
    }

    public function test_duplicate_category_slug_is_validation_error_and_icon_is_optional(): void
    {
        $admin = $this->user('admin');
        $this->actingAs($admin)->post('/admin/categories', ['name' => 'Kartu ID'])->assertRedirect()->assertSessionHasNoErrors();
        $this->post('/admin/categories', ['name' => 'Kartu-ID'])->assertSessionHasErrors('name');
        $this->assertDatabaseHas('categories', ['slug' => 'kartu-id', 'icon' => 'tag']);
    }

    public function test_inactive_bearer_sessions_are_rejected_for_every_protected_endpoint(): void
    {
        $user = $this->user();
        $token = $user->createToken('session')->plainTextToken;
        $user->update(['is_active' => false]);
        $this->withToken($token)->getJson('/api/user')->assertForbidden()->assertJsonPath('code', 'account_inactive');
        $this->getJson('/api/notifications')->assertForbidden();
    }

    public function test_history_notifications_and_unread_count_are_paginated_independently(): void
    {
        $owner = $this->user();
        for ($i = 0; $i < 23; $i++) {
            $this->item($owner);
            Notification::create(['user_id' => $owner->id, 'title' => 'Info', 'message' => 'Test', 'is_read' => false]);
        }
        $this->actingAs($owner, 'sanctum')->getJson('/api/user/my-reports')->assertJsonCount(20, 'data')->assertJsonPath('meta.last_page', 2);
        $this->getJson('/api/user/my-reports?page=2')->assertJsonCount(3, 'data');
        $this->getJson('/api/notifications')->assertJsonCount(20, 'data')->assertJsonPath('unread_count', 23);
        $this->getJson('/api/notifications/unread-count')->assertJsonPath('unread_count', 23);
    }

    public function test_future_dates_and_invalid_phones_are_rejected_and_missing_photo_uses_placeholder(): void
    {
        $owner = $this->user();
        $item = $this->item($owner);
        $payload = ['title' => 'Dompet', 'type' => 'hilang', 'category_id' => $item->category_id, 'location_id' => $item->location_id];
        $this->actingAs($owner, 'sanctum')->postJson('/api/items', $payload + ['incident_date' => today()->addDay()->toDateString()])->assertUnprocessable();
        $this->postJson('/api/user/profile', ['phone_number' => 'bukan nomor'])->assertUnprocessable();
        $this->postJson('/api/items', $payload + ['incident_date' => today()->toDateString()])->assertCreated()->assertJsonPath('data.image_url', url('/images/no-photo.png'));
    }

    public function test_password_recovery_revokes_sessions_and_registration_status_is_explicit(): void
    {
        NotificationFacade::fake();
        $owner = $this->user();
        $token = $owner->createToken('lost-device')->plainTextToken;
        $this->postJson('/api/forgot-password', ['email' => $owner->email])->assertOk();
        NotificationFacade::assertSentTo($owner, ResetPassword::class, function ($notification) use ($owner) {
            $this->postJson('/api/reset-password', ['email' => $owner->email, 'token' => $notification->token, 'password' => 'Recovered123', 'password_confirmation' => 'Recovered123'])->assertOk();

            return true;
        });
        $this->assertSame(0, $owner->tokens()->count());
        $this->withToken($token)->getJson('/api/user')->assertUnauthorized();
        $this->postJson('/api/register', ['name' => 'Pending', 'email' => 'pending@example.com', 'password' => 'Password123'])->assertCreated();
        $this->assertDatabaseHas('users', ['email' => 'pending@example.com', 'account_status' => 'pending', 'is_active' => false]);
    }

    public function test_admin_can_distinguish_rejected_registration_from_suspended_account_and_view_audit(): void
    {
        $admin = $this->user('admin');
        $pending = $this->user();
        $pending->update(['is_active' => false, 'account_status' => 'pending']);
        $this->actingAs($admin)->patch("/admin/users/{$pending->id}/reject", ['status_reason' => 'Data kampus belum sesuai'])->assertSessionHasNoErrors();
        $this->assertDatabaseHas('users', ['id' => $pending->id, 'account_status' => 'rejected']);
        $this->patch("/admin/users/{$pending->id}/toggle-active")->assertSessionHasNoErrors();
        $this->assertDatabaseHas('users', ['id' => $pending->id, 'account_status' => 'active']);
        $this->patch("/admin/users/{$pending->id}/toggle-active", ['status_reason' => 'Ditangguhkan untuk pemeriksaan'])->assertSessionHasNoErrors();
        $this->assertDatabaseHas('users', ['id' => $pending->id, 'account_status' => 'suspended']);
        $this->get('/admin/audit')->assertOk()->assertSee('account.registration_rejected');
    }

    public function test_legacy_orphaned_statuses_and_assignments_are_repaired_idempotently(): void
    {
        $owner = $this->user();
        $invalidOfficer = $this->user();
        $item = $this->item($owner, ['status' => 'terverifikasi', 'assigned_officer_id' => $invalidOfficer->id, 'is_entrusted' => true]);
        $migration = require base_path('database/migrations/2026_12_16_000003_repair_orphaned_workflows.php');
        $migration->up();
        $this->assertSame('aktif', $item->fresh()->status);
        $this->assertNull($item->fresh()->assigned_officer_id);
        $count = AuditLog::count();
        $migration->up();
        $this->assertSame($count, AuditLog::count());
    }
}
