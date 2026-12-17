<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use RuntimeException;
use Symfony\Component\Process\Process;

class BackupCommand extends Command
{
    protected $signature = 'findit:backup';

    protected $description = 'Membuat backup konsisten database SQLite/MySQL beserta media, di storage privat';

    public function handle(): int
    {
        $disk = Storage::disk('local');
        $folder = 'backups/'.now()->format('Ymd_His').'_'.Str::random(8);
        $disk->makeDirectory($folder);
        $driver = DB::connection()->getDriverName();
        $databaseName = 'database.'.($driver === 'sqlite' ? 'sqlite' : 'sql');
        $databasePath = $disk->path($folder.'/'.$databaseName);
        try {
            if ($driver === 'sqlite') {
                $pdo = DB::connection()->getPdo();
                // VACUUM INTO creates a transactionally consistent SQLite snapshot, including WAL data.
                $pdo->exec('VACUUM INTO '.$pdo->quote($databasePath));
            } elseif ($driver === 'mysql') {
                $this->dumpMysql($databasePath, $disk->path($folder.'/connection.cnf'));
            } else {
                throw new RuntimeException('Driver backup belum didukung: '.$driver);
            }
            $checksums = [$databaseName => hash_file('sha256', $databasePath)];
            foreach (['public', 'local'] as $name) {
                $source = Storage::disk($name);
                foreach ($source->allFiles() as $path) {
                    if (str_starts_with($path, 'backups/') || str_ends_with($path, '.gitignore')) {
                        continue;
                    }
                    $relative = 'media/'.$name.'/'.$path;
                    $stream = $source->readStream($path);
                    if (! is_resource($stream)) {
                        throw new RuntimeException('Tidak dapat membaca media saat backup.');
                    }
                    try {
                        if (! $disk->put($folder.'/'.$relative, $stream)) {
                            throw new RuntimeException('Gagal menyimpan salinan media.');
                        }
                    } finally {
                        fclose($stream);
                    }
                    $checksums[$relative] = hash_file('sha256', $disk->path($folder.'/'.$relative));
                }
            }
            // A completed manifest marks a complete backup. Partial backups have no manifest.
            if (! $disk->put($folder.'/manifest.json', json_encode([
                'format' => 1, 'driver' => $driver, 'created_at' => now()->toIso8601String(), 'sha256' => $checksums,
            ], JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR))) {
                throw new RuntimeException('Gagal menyimpan manifest backup.');
            }
            $this->info('Backup: '.$disk->path($folder));
            $this->comment('Salin seluruh folder ke penyimpanan terenkripsi di luar server. APP_KEY tidak disertakan.');

            return self::SUCCESS;
        } catch (\Throwable $e) {
            $this->error('Backup gagal: '.$e->getMessage());

            return self::FAILURE;
        }
    }

    private function dumpMysql(string $destination, string $credentials): void
    {
        $config = DB::connection()->getConfig();
        $escape = fn ($value) => '"'.str_replace(['\\', '"', "\n", "\r"], ['\\\\', '\\"', '\\n', '\\r'], (string) $value).'"';
        file_put_contents($credentials, "[client]\nuser=".$escape($config['username'])."\npassword=".$escape($config['password'])."\nhost=".$escape($config['host'])."\nport=".(int) $config['port']."\n");
        @chmod($credentials, 0600);
        $handle = fopen($destination, 'wb');
        try {
            $process = new Process(['mysqldump', '--defaults-extra-file='.$credentials, '--single-transaction', '--no-tablespaces', '--routines', '--triggers', $config['database']]);
            $process->setTimeout(600);
            $process->run(function ($type, $data) use ($handle) {
                if ($type === Process::OUT && fwrite($handle, $data) === false) {
                    throw new RuntimeException('Gagal menulis snapshot MySQL.');
                }
            });
            if (! $process->isSuccessful()) {
                throw new RuntimeException('mysqldump gagal; pastikan binary tersedia dan akun memiliki hak backup.');
            }
        } finally {
            if (is_resource($handle)) {
                fclose($handle);
            }
            if (is_file($credentials)) {
                unlink($credentials);
            }
        }
    }
}
