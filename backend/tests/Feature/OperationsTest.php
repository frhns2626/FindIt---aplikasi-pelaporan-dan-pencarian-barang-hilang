<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Claim;
use App\Models\Item;
use App\Models\Location;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseMigrations;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class OperationsTest extends TestCase
{
    use DatabaseMigrations;

    public function test_sqlite_backup_can_be_verified_and_contains_database_and_media(): void
    {
        if (DB::connection()->getDriverName() !== 'sqlite') {
            $this->markTestSkipped('This snapshot test exercises the SQLite backup path.');
        }
        Storage::fake('local');
        Storage::fake('public');
        User::factory()->create();
        Storage::disk('public')->put('items/photo.jpg', 'photo');
        Storage::disk('local')->put('claims/proof.jpg', 'private proof');
        $this->artisan('findit:backup')->assertSuccessful();
        $manifestPath = collect(Storage::disk('local')->allFiles('backups'))->first(fn ($path) => str_ends_with($path, '/manifest.json'));
        $this->assertNotNull($manifestPath);
        $folder = basename(dirname($manifestPath));
        $this->artisan('findit:backup-verify', ['folder' => $folder])->assertSuccessful();
        $db = new \PDO('sqlite:'.Storage::disk('local')->path('backups/'.$folder.'/database.sqlite'));
        $this->assertSame(1, (int) $db->query('SELECT COUNT(*) FROM users')->fetchColumn());
        Storage::disk('local')->put('backups/'.$folder.'/media/local/claims/proof.jpg', 'corrupted');
        $this->artisan('findit:backup-verify', ['folder' => $folder])->assertFailed();
    }

    public function test_media_audit_reports_missing_proofs_without_deleting_other_files(): void
    {
        Storage::fake('local');
        Storage::fake('public');
        Storage::disk('public')->put('items/orphan.jpg', 'orphan');
        $this->artisan('findit:media-audit')->assertSuccessful();
        Storage::disk('public')->assertExists('items/orphan.jpg');
        $owner = User::factory()->create();
        $category = Category::create(['name' => 'Elektronik', 'slug' => 'elektronik']);
        $location = Location::create(['name' => 'Kampus']);
        $item = Item::create(['user_id' => $owner->id, 'category_id' => $category->id, 'location_id' => $location->id, 'title' => 'Laptop', 'type' => 'ditemukan', 'status' => 'aktif', 'incident_date' => today()]);
        Claim::create(['item_id' => $item->id, 'user_id' => $owner->id, 'proof_description' => 'Test', 'proof_image' => 'claims/missing.jpg', 'status' => 'menunggu']);
        $this->artisan('findit:media-audit')->assertFailed();
        Storage::disk('public')->assertExists('items/orphan.jpg');
        $this->artisan('findit:backup-verify', ['folder' => '../../public'])->assertFailed();
    }
}
