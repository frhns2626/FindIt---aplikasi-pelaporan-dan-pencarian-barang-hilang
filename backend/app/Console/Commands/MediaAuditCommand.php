<?php

namespace App\Console\Commands;

use App\Services\MediaStorageService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class MediaAuditCommand extends Command
{
    protected $signature = 'findit:media-audit {--delete-orphans : Hapus hanya file tanpa referensi yang lebih tua dari 24 jam}';

    protected $description = 'Memeriksa bukti hilang dan file yatim; tanpa opsi hanya menampilkan laporan';

    public function handle(): int
    {
        $references = ['public' => [], 'local' => []];
        foreach ([['item_images', 'image_path', 'public'], ['users', 'avatar', 'public'], ['claims', 'proof_image', 'local'], ['found_reports', 'proof_image', 'local']] as [$table, $column, $disk]) {
            foreach (DB::table($table)->whereNotNull($column)->pluck($column) as $value) {
                $path = app(MediaStorageService::class)->ownedPath($disk, $value);
                if ($path) {
                    $references[$disk][$path] = true;
                }
            }
        }
        $missing = 0;
        $orphans = 0;
        $deleted = 0;
        foreach ($references as $name => $paths) {
            $disk = Storage::disk($name);
            foreach ($paths as $path => $_) {
                if (! $disk->exists($path)) {
                    $this->warn("Hilang: {$name}/{$path}");
                    $missing++;
                }
            }
            foreach ($disk->allFiles() as $path) {
                if (! app(MediaStorageService::class)->ownedPath($name, $path) || isset($paths[$path])) {
                    continue;
                }
                $orphans++;
                if ($this->option('delete-orphans') && $disk->lastModified($path) < now()->subDay()->timestamp) {
                    if ($disk->delete($path)) {
                        $deleted++;
                    }
                }
            }
        }
        $this->info("Referensi hilang: {$missing}; file yatim: {$orphans}; dihapus: {$deleted}.");

        return $missing > 0 ? self::FAILURE : self::SUCCESS;
    }
}
