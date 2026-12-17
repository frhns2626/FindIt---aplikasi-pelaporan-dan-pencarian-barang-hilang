<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;

class MediaStorageService
{
    public function deleteAfterCommit(string $disk, ?string $value): void
    {
        $path = $this->ownedPath($disk, $value);
        if (! $path) {
            return;
        }
        DB::afterCommit(function () use ($disk, $path) {
            try {
                if (! Storage::disk($disk)->delete($path)) {
                    Log::warning('Cleanup media perlu dicoba ulang.', compact('disk', 'path'));
                }
            } catch (\Throwable $e) {
                report($e);
            }
        });
    }

    public function ownedPath(string $disk, ?string $value): ?string
    {
        if (! $value) {
            return null;
        }
        if (str_starts_with($value, 'http://') || str_starts_with($value, 'https://')) {
            if (parse_url($value, PHP_URL_HOST) !== parse_url(config('app.url'), PHP_URL_HOST)) {
                return null;
            }
            $value = parse_url($value, PHP_URL_PATH) ?: '';
        }
        $value = preg_replace('~^/?storage/~', '', $value);
        $folders = $disk === 'public' ? 'items|avatars' : 'claims|found_reports';

        return preg_match('~^(?:'.$folders.')/[a-zA-Z0-9_.-]+$~', $value) ? $value : null;
    }
}
