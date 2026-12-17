<?php

namespace Tests\Feature;

use App\Models\AuditLog;
use App\Models\Category;
use App\Models\Claim;
use App\Models\FoundReport;
use App\Models\Item;
use App\Models\Location;
use App\Models\User;
use App\Services\AccountManagementService;
use App\Services\ClaimWorkflowService;
use Illuminate\Auth\Access\AuthorizationException;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\TestCase;

class WorkflowIntegrityTest extends TestCase
{
    use RefreshDatabase;

    public static function itemTypes(): array
    {
        return ['claim' => [Item::TYPE_DITEMUKAN], 'found report' => [Item::TYPE_HILANG]];
    }

    private function user(string $role = 'user'): User
    {
        return User::factory()->create(['role' => $role, 'is_active' => true, 'phone_number' => '081234567890']);
    }

    private function item(User $owner, string $type, array $extra = []): Item
    {
        return Item::create(array_merge([
            'user_id' => $owner->id,
            'category_id' => Category::firstOrCreate(['slug' => 'elektronik'], ['name' => 'Elektronik'])->id,
            'location_id' => Location::firstOrCreate(['name' => 'Perpustakaan'])->id,
            'title' => 'Laptop', 'type' => $type, 'status' => Item::STATUS_AKTIF,
            'incident_date' => today()->subDay(),
        ], $extra));
    }

    private function submission(Item $item, User $user, string $status = 'menunggu'): Claim|FoundReport
    {
        if ($item->type === Item::TYPE_DITEMUKAN) {
            return Claim::create([
                'item_id' => $item->id, 'user_id' => $user->id,
                'proof_description' => 'Serial rahasia 12345', 'status' => $status,
            ]);
        }

        return FoundReport::create([
            'item_id' => $item->id, 'finder_id' => $user->id, 'found_location' => 'Pos Satpam',
            'found_date' => today(), 'description' => 'Serial rahasia 12345', 'status' => $status,
        ]);
    }

    private function decisionUrl(Claim|FoundReport $submission): string
    {
        $path = $submission instanceof Claim ? 'claims' : 'found-reports';

        return "/api/{$path}/{$submission->id}/status";
    }

    #[DataProvider('itemTypes')]
    public function test_legacy_assigned_officer_cannot_decide_own_submission(string $type): void
    {
        $owner = $this->user();
        $officer = $this->user('petugas');
        $item = $this->item($owner, $type);
        $submission = $this->submission($item, $officer);
        // Simulate an assignment made before this protection existed.
        $item->update(['assigned_officer_id' => $officer->id]);

        foreach (['disetujui', 'ditolak'] as $status) {
            $this->actingAs($officer)->patchJson($this->decisionUrl($submission), ['status' => $status])
                ->assertForbidden();
        }
        $list = $type === Item::TYPE_DITEMUKAN ? 'claims' : 'found_reports';
        $this->getJson("/api/items/{$item->id}")->assertOk()
            ->assertJsonPath("data.{$list}.0.can_decide", false)
            ->assertJsonPath("data.{$list}.0.can_cancel", true);
        $this->assertSame('menunggu', $submission->fresh()->status);
        $this->assertNull($submission->fresh()->decided_by);
        $this->actingAs($owner)->patchJson($this->decisionUrl($submission), ['status' => 'disetujui'])->assertOk();
        $this->assertSame($owner->id, $submission->fresh()->decided_by);
    }

    #[DataProvider('itemTypes')]
    public function test_assignment_rejects_officer_with_pending_or_approved_submission(string $type): void
    {
        $admin = $this->user('admin');
        $officer = $this->user('petugas');
        $item = $this->item($this->user(), $type);
        $submission = $this->submission($item, $officer);
        foreach (['menunggu', 'disetujui'] as $status) {
            $submission->update(['status' => $status]);
            $this->actingAs($admin)->postJson("/admin/items/{$item->id}/assign-officer", [
                'assigned_officer_id' => $officer->id,
            ])->assertUnprocessable()->assertJsonValidationErrors('assigned_officer_id');
            $this->assertNull($item->fresh()->assigned_officer_id);
        }
        $submission->update(['status' => 'dibatalkan']);
        $this->post("/admin/items/{$item->id}/assign-officer", ['assigned_officer_id' => $officer->id])->assertRedirect();
        $this->assertSame($officer->id, $item->fresh()->assigned_officer_id);
    }

    #[DataProvider('itemTypes')]
    public function test_api_and_admin_cannot_close_without_valid_verification(string $type): void
    {
        $owner = $this->user();
        $admin = $this->user('admin');
        foreach (['empty', 'pending', 'active-approved', 'verified-empty', 'wrong-type', 'flagged'] as $case) {
            $status = in_array($case, ['verified-empty', 'wrong-type', 'flagged']) ? 'terverifikasi' : 'aktif';
            $item = $this->item($owner, $type, ['status' => $status, 'is_flagged' => $case === 'flagged']);
            if (in_array($case, ['pending', 'active-approved', 'flagged'])) {
                $this->submission($item, $this->user(), $case === 'pending' ? 'menunggu' : 'disetujui');
            }
            if ($case === 'wrong-type') {
                $otherType = $type === Item::TYPE_HILANG ? Item::TYPE_DITEMUKAN : Item::TYPE_HILANG;
                $wrongItem = clone $item;
                $wrongItem->type = $otherType;
                $this->submission($wrongItem, $this->user(), 'disetujui');
            }
            $this->actingAs($owner)->postJson("/api/items/{$item->id}/close")->assertUnprocessable();
            $this->actingAs($admin)->postJson("/admin/items/{$item->id}/close")->assertUnprocessable();
            $this->assertSame($status, $item->fresh()->status, $case);
            $this->assertNull($item->fresh()->closed_at, $case);
            $this->assertNull($item->fresh()->closed_by, $case);
        }
        $this->assertSame(0, AuditLog::where('event', 'item.closed')->count());
    }

    #[DataProvider('itemTypes')]
    public function test_approved_handoff_can_be_closed_by_owner_or_admin(string $type): void
    {
        $owner = $this->user();
        $admin = $this->user('admin');
        foreach ([$owner, $admin] as $closer) {
            $item = $this->item($owner, $type);
            $submission = $this->submission($item, $this->user());
            $this->actingAs($owner)->patchJson($this->decisionUrl($submission), ['status' => 'disetujui'])->assertOk();
            $this->getJson("/api/items/{$item->id}")->assertOk()
                ->assertJsonPath('data.can_close', true)->assertJsonPath('data.can_delete', false);
            $prefix = $closer->isAdmin() ? '/admin' : '/api';
            $response = $this->actingAs($closer)->postJson("{$prefix}/items/{$item->id}/close");
            $closer->isAdmin() ? $response->assertRedirect() : $response->assertOk();
            $this->assertSame('ditutup', $item->fresh()->status);
            $this->assertSame($closer->id, $item->fresh()->closed_by);
            $this->assertNotNull($item->fresh()->closed_at);
        }
        $this->assertSame(2, AuditLog::where('event', 'item.closed')->count());
    }

    #[DataProvider('itemTypes')]
    public function test_owner_and_admin_cannot_delete_handoff_or_its_proof(string $type): void
    {
        Storage::fake('local');
        $owner = $this->user();
        $admin = $this->user('admin');
        $item = $this->item($owner, $type, ['status' => 'terverifikasi']);
        $submission = $this->submission($item, $this->user(), 'disetujui');
        $submission->update(['proof_image' => 'proofs/handoff.jpg']);
        Storage::disk('local')->put('proofs/handoff.jpg', 'original proof');

        $this->actingAs($owner)->deleteJson("/api/items/{$item->id}")->assertForbidden();
        $this->actingAs($admin)->deleteJson("/api/items/{$item->id}")->assertForbidden();
        $this->deleteJson("/admin/items/{$item->id}")->assertForbidden();
        $this->assertModelExists($item);
        $this->assertModelExists($submission);
        Storage::disk('local')->assertExists('proofs/handoff.jpg');
        $this->assertSame(0, AuditLog::where('event', 'item.deleted')->count());

        // A completed handoff can still be deleted through the admin dashboard.
        $this->post("/admin/items/{$item->id}/close")->assertRedirect();
        $this->delete("/admin/items/{$item->id}")->assertRedirect();
        $this->assertModelMissing($item);
    }

    #[DataProvider('itemTypes')]
    public function test_delete_rechecks_current_state_instead_of_stale_item(string $type): void
    {
        $owner = $this->user();
        $staleItem = $this->item($owner, $type);
        $this->assertTrue($owner->can('delete', $staleItem));
        $this->submission($staleItem, $this->user(), 'disetujui');
        Item::whereKey($staleItem->id)->update(['status' => 'terverifikasi']);
        try {
            app(ClaimWorkflowService::class)->deleteItem($owner, $staleItem);
            $this->fail('Deletion must recheck the locked item.');
        } catch (AuthorizationException) {
            $this->assertModelExists($staleItem);
        }
    }

    #[DataProvider('itemTypes')]
    public function test_inconsistent_active_approved_handoff_cannot_be_deleted_via_account(string $type): void
    {
        $owner = $this->user();
        $item = $this->item($owner, $type);
        $submission = $this->submission($item, $this->user(), 'disetujui');
        $this->actingAs($owner)->deleteJson("/api/items/{$item->id}")->assertForbidden();
        try {
            app(AccountManagementService::class)->delete($owner);
            $this->fail('An approved handoff must block account deletion.');
        } catch (ValidationException) {
            $this->assertModelExists($owner);
            $this->assertModelExists($item);
            $this->assertModelExists($submission);
        }
    }
}
