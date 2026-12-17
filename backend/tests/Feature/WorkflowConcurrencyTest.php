<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Claim;
use App\Models\Item;
use App\Models\Location;
use App\Models\User;
use Illuminate\Foundation\Testing\DatabaseMigrations;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\Process\Process;
use Tests\TestCase;

class WorkflowConcurrencyTest extends TestCase
{
    use DatabaseMigrations;

    public function test_deletion_waits_for_approval_and_preserves_the_handoff(): void
    {
        if (DB::connection()->getDriverName() !== 'mysql') {
            $this->markTestSkipped('Requires a dedicated MySQL test database; CI runs this test with MySQL.');
        }
        $owner = User::factory()->create(['role' => 'user', 'is_active' => true, 'phone_number' => '081234567890']);
        $claimant = User::factory()->create(['role' => 'user', 'is_active' => true, 'phone_number' => '081234567891']);
        $item = Item::create([
            'user_id' => $owner->id,
            'category_id' => Category::create(['name' => 'Elektronik', 'slug' => 'elektronik'])->id,
            'location_id' => Location::create(['name' => 'Kampus'])->id,
            'title' => 'Laptop', 'type' => 'ditemukan', 'status' => 'aktif', 'incident_date' => today(),
        ]);
        $claim = Claim::create(['item_id' => $item->id, 'user_id' => $claimant->id, 'proof_description' => 'Serial test', 'status' => 'menunggu']);
        $prefix = storage_path('framework/testing/delete_race_'.Str::random(12));
        $worker = $prefix.'.php';
        file_put_contents($worker, <<<'PHP'
<?php
$root = dirname(__DIR__, 3);
require $root.'/vendor/autoload.php';
$app = require $root.'/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
config(['database.default' => 'mysql', 'database.connections.mysql' => json_decode(base64_decode(getenv('FINDIT_TEST_DB_CONFIG')), true), 'cache.default' => 'array']);
Illuminate\Support\Facades\DB::purge('mysql');
$owner = App\Models\User::findOrFail((int) $argv[1]);
$staleItem = App\Models\Item::findOrFail((int) $argv[2]);
touch($argv[3].'.ready');
try {
    app(App\Services\ClaimWorkflowService::class)->deleteItem($owner, $staleItem);
    exit(0);
} catch (Illuminate\Auth\Access\AuthorizationException $e) {
    exit(2);
}
PHP);
        $process = new Process([PHP_BINARY, $worker, (string) $owner->id, (string) $item->id, $prefix], base_path(), [
            'APP_ENV' => 'testing',
            'FINDIT_TEST_DB_CONFIG' => base64_encode(json_encode(DB::connection()->getConfig())),
        ]);
        $process->setTimeout(30);
        try {
            DB::beginTransaction();
            Item::whereKey($item->id)->lockForUpdate()->firstOrFail();
            $process->start();
            $deadline = microtime(true) + 20;
            while (! is_file($prefix.'.ready')) {
                if (! $process->isRunning() || microtime(true) > $deadline) {
                    $this->fail('Deletion worker did not reach the locked item: '.$process->getErrorOutput().$process->getOutput());
                }
                usleep(10000);
            }
            app(\App\Services\ClaimWorkflowService::class)->decideClaim($owner, $claim, 'disetujui');
            DB::commit();

            $this->assertSame(2, $process->wait(), 'Deletion must refuse the handoff after approval commits.');
            $this->assertSame('terverifikasi', $item->fresh()->status);
            $this->assertSame('disetujui', $claim->fresh()->status);
        } finally {
            if (DB::transactionLevel() > 0) {
                DB::rollBack();
            }
            if ($process->isRunning()) {
                $process->stop();
            }
            foreach ([$worker, $prefix.'.ready'] as $path) {
                if (is_file($path)) {
                    unlink($path);
                }
            }
        }
    }

    public function test_simultaneous_decisions_allow_exactly_one_approved_claim(): void
    {
        if (DB::connection()->getDriverName() !== 'mysql') {
            $this->markTestSkipped('Requires a dedicated MySQL test database; CI runs this test with MySQL.');
        }
        $owner = User::factory()->create(['role' => 'user', 'is_active' => true, 'phone_number' => '081234567890']);
        $category = Category::create(['name' => 'Elektronik', 'slug' => 'elektronik']);
        $location = Location::create(['name' => 'Kampus']);
        $item = Item::create(['user_id' => $owner->id, 'category_id' => $category->id, 'location_id' => $location->id, 'title' => 'Laptop', 'type' => 'ditemukan', 'status' => 'aktif', 'incident_date' => today()]);
        $claims = [];
        for ($i = 0; $i < 2; $i++) {
            $claimant = User::factory()->create(['role' => 'user', 'is_active' => true, 'phone_number' => '081234567891']);
            $claims[] = Claim::create(['item_id' => $item->id, 'user_id' => $claimant->id, 'proof_description' => 'Serial test', 'status' => 'menunggu']);
        }
        $prefix = storage_path('framework/testing/concurrency_'.Str::random(12));
        $worker = $prefix.'.php';
        file_put_contents($worker, <<<'PHP'
<?php
$root = dirname(__DIR__, 3);
require $root.'/vendor/autoload.php';
$app = require $root.'/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$connection = json_decode(base64_decode(getenv('FINDIT_TEST_DB_CONFIG')), true);
config(['database.default' => 'mysql', 'database.connections.mysql' => $connection, 'cache.default' => 'array']);
Illuminate\Support\Facades\DB::purge('mysql');
touch($argv[3].'.'.$argv[2].'.ready');
$deadline = microtime(true) + 20;
while (!is_file($argv[3].'.go')) {
    if (microtime(true) > $deadline) exit(4);
    usleep(10000);
}
try {
    app(App\Services\ClaimWorkflowService::class)->decideClaim(
        App\Models\User::findOrFail((int) $argv[1]),
        App\Models\Claim::findOrFail((int) $argv[2]), 'disetujui'
    );
    exit(0);
} catch (Illuminate\Validation\ValidationException $e) {
    exit(2);
}
PHP);
        $processes = [];
        try {
            foreach ($claims as $claim) {
                $process = new Process([PHP_BINARY, $worker, (string) $owner->id, (string) $claim->id, $prefix], base_path(), [
                    'APP_ENV' => 'testing',
                    'FINDIT_TEST_DB_CONFIG' => base64_encode(json_encode(DB::connection()->getConfig())),
                ]);
                $process->setTimeout(30);
                $process->start();
                $processes[] = $process;
            }
            $deadline = microtime(true) + 20;
            while (! is_file($prefix.'.'.$claims[0]->id.'.ready') || ! is_file($prefix.'.'.$claims[1]->id.'.ready')) {
                foreach ($processes as $process) {
                    if (! $process->isRunning()) {
                        $this->fail('Concurrent worker stopped: '.$process->getErrorOutput().$process->getOutput());
                    }
                }
                if (microtime(true) > $deadline) {
                    $this->fail('Concurrent workers did not reach the decision barrier.');
                }
                usleep(10000);
            }
            touch($prefix.'.go');
            $codes = array_map(fn ($process) => $process->wait(), $processes);
            sort($codes);
            $this->assertSame([0, 2], $codes, 'Only one simultaneous decision should succeed.');
            $this->assertSame(1, $item->claims()->where('status', 'disetujui')->count());
            $this->assertSame(1, $item->claims()->where('status', 'ditolak')->count());
            $this->assertSame('terverifikasi', $item->fresh()->status);
        } finally {
            foreach ($processes as $process) {
                if ($process->isRunning()) {
                    $process->stop();
                }
            }
            foreach ([$worker, $prefix.'.go', $prefix.'.'.$claims[0]->id.'.ready', $prefix.'.'.$claims[1]->id.'.ready'] as $path) {
                if (is_file($path)) {
                    unlink($path);
                }
            }
        }
    }
}
