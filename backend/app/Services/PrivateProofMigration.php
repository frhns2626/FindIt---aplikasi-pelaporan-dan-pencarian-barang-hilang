<?php

namespace App\Services;

use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use RuntimeException;

class PrivateProofMigration
{
    public function run(): void
    {
        foreach (['claims', 'found_reports'] as $table) {
            DB::table($table)->whereNotNull('proof_image')->orderBy('id')->chunkById(100, function ($rows) use ($table) {
                foreach ($rows as $row) {
                    $this->move($table, $row->id, $row->proof_image);
                }
            });
        }
    }

    private function move(string $table, int $id, string $raw): void
    {
        if ($raw === '') {
            return;
        }
        $path = preg_replace('~^.*?/storage/~', '', $raw);
        $path = preg_replace('~^storage/~', '', $path);
        if (! preg_match('~^'.preg_quote($table, '~').'/[a-zA-Z0-9_.-]+$~', $path)) {
            throw new RuntimeException("Path bukti tidak aman: {$table} #{$id}.");
        }
        $source = Storage::disk('public');
        $target = Storage::disk('local');
        if ($source->exists($path)) {
            if (! $target->exists($path)) {
                $stream = $source->readStream($path);
                if (! is_resource($stream)) {
                    throw new RuntimeException("Tidak dapat membaca bukti {$table} #{$id}; file asal dipertahankan.");
                }
                try {
                    if (! $target->writeStream($path, $stream)) {
                        throw new RuntimeException("Gagal menyalin bukti {$table} #{$id}; file asal dipertahankan.");
                    }
                } finally {
                    fclose($stream);
                }
            }
            if ($this->checksum($source, $path) !== $this->checksum($target, $path)) {
                throw new RuntimeException("Checksum bukti {$table} #{$id} berbeda; file asal dipertahankan.");
            }
            // Database failure leaves both copies intact; a retry is safe.
            DB::table($table)->where('id', $id)->update(['proof_image' => $path]);
            if (! $source->delete($path)) {
                throw new RuntimeException("Salinan privat aman, tetapi bukti public {$table} #{$id} belum dapat dihapus.");
            }
        } elseif ($target->exists($path)) {
            DB::table($table)->where('id', $id)->update(['proof_image' => $path]);
        } else {
            Log::warning('Bukti tidak ditemukan; pulihkan dari backup bila tersedia.', ['table' => $table, 'id' => $id]);
        }
    }

    private function checksum($disk, string $path): string
    {
        $stream = $disk->readStream($path);
        if (! is_resource($stream)) {
            throw new RuntimeException('Tidak dapat memverifikasi salinan bukti; file asal dipertahankan.');
        }
        try {
            $hash = hash_init('sha256');
            hash_update_stream($hash, $stream);

            return hash_final($hash);
        } finally {
            fclose($stream);
        }
    }
}
