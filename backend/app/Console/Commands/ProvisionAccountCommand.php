<?php

namespace App\Console\Commands;

use App\Models\AuditLog;
use App\Models\User;
use App\Rules\WhatsAppNumber;
use App\Services\AccountManagementService;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class ProvisionAccountCommand extends Command
{
    protected $signature = 'findit:account
                            {email : Email akun}
                            {--name= : Nama lengkap pengguna}
                            {--role=admin : Role akun (user, petugas, admin)}
                            {--password= : Password baru (jika kosong akan diminta secara interaktif)}
                            {--phone= : Nomor WhatsApp opsional}';

    protected $description = 'Membuat atau memperbarui akun admin/petugas/user secara aman tanpa password bawaan di kode';

    public function handle(): int
    {
        $email = strtolower(trim((string) $this->argument('email')));
        $role = (string) $this->option('role');

        if (! in_array($role, User::ROLES, true)) {
            $this->error('Role tidak valid. Gunakan: user, petugas, atau admin.');

            return self::FAILURE;
        }

        $name = $this->option('name') ?: $this->ask('Nama lengkap', 'Administrator FindIt');
        $password = $this->option('password') ?: $this->secret('Password (minimal 8 karakter)');

        if (! is_string($password) || strlen($password) < 8) {
            $this->error('Password minimal harus 8 karakter.');

            return self::FAILURE;
        }

        if (! filter_var($email, FILTER_VALIDATE_EMAIL) || ($this->option('phone') && ! WhatsAppNumber::valid($this->option('phone')))) {
            $this->error('Email atau nomor WhatsApp tidak valid.');

            return self::FAILURE;
        }
        $existing = User::where('email', $email)->first();
        $user = DB::transaction(function () use ($email, $name, $password, $role, $existing) {
            if ($existing && $role !== User::ROLE_PETUGAS) {
                app(AccountManagementService::class)->releaseAssignments($existing);
            }

            $user = User::updateOrCreate(
                ['email' => $email],
                [
                    'name' => $name,
                    'password' => Hash::make($password),
                    'role' => $role,
                    'is_active' => true,
                    'account_status' => 'active',
                    'status_reason' => null,
                    'phone_number' => $this->option('phone') ?: ($existing?->phone_number),
                    'avatar' => $existing?->avatar ?? ('https://ui-avatars.com/api/?name='.urlencode($name).'&background=0D9488&color=fff'),
                ]
            );

            $user->tokens()->delete();
            DB::table('sessions')->where('user_id', $user->id)->delete();
            AuditLog::record('account.provisioned', $user, ['role' => $role]);

            return $user;
        }, 3);

        $this->info("Akun {$user->email} berhasil disimpan dengan role '{$user->role}'.");

        return self::SUCCESS;
    }
}
