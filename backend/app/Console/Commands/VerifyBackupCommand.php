<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Facades\Storage;

class VerifyBackupCommand extends Command
{
    protected $signature = 'findit:backup-verify {folder : Nama folder di storage/app/private/backups}';

    protected $description = 'Memeriksa kelengkapan dan checksum backup tanpa mengubah data aplikasi';

    public function handle(): int
    {
        $folder = (string) $this->argument('folder');
        if (! preg_match('/^[0-9]{8}_[0-9]{6}_[a-zA-Z0-9]{8}$/', $folder)) {
            $this->error('Gunakan nama folder backup, bukan path absolut.');

            return self::FAILURE;
        }
        $disk = Storage::disk('local');
        try {
            $manifest = json_decode($disk->get('backups/'.$folder.'/manifest.json'), true, flags: JSON_THROW_ON_ERROR);
            if (($manifest['format'] ?? null) !== 1 || empty($manifest['sha256'])) {
                throw new \RuntimeException('Manifest tidak valid atau backup belum selesai.');
            }
            foreach ($manifest['sha256'] as $path => $checksum) {
                if (str_contains($path, '..') || str_contains($path, '\\') || ! preg_match('~^(database\.(sqlite|sql)|media/(public|local)/[^\x00]+)$~', $path)) {
                    throw new \RuntimeException('Path manifest tidak aman.');
                }
                $file = 'backups/'.$folder.'/'.$path;
                if (! $disk->exists($file) || ! hash_equals($checksum, hash_file('sha256', $disk->path($file)))) {
                    throw new \RuntimeException('File hilang atau checksum berbeda: '.$path);
                }
            }
            $this->info('Backup lengkap dan checksum cocok.');

            return self::SUCCESS;
        } catch (\Throwable $e) {
            $this->error('Verifikasi gagal: '.$e->getMessage());

            return self::FAILURE;
        }
    }
}
