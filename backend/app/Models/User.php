<?php

namespace App\Models;

use App\Http\Resources\ItemResource;
use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    public const ROLE_USER = 'user';

    public const ROLE_PETUGAS = 'petugas';

    public const ROLE_ADMIN = 'admin';

    public const ROLES = [
        self::ROLE_USER,
        self::ROLE_PETUGAS,
        self::ROLE_ADMIN,
    ];

    protected $fillable = [
        'name',
        'email',
        'password',
        'phone_number',
        'avatar',
        'role',
        'is_active',
        'account_status',
        'status_reason',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'is_active' => 'boolean',
        ];
    }

    public function getAvatarAttribute(?string $value): ?string
    {
        return $value ? ItemResource::resolveMediaUrl($value) : null;
    }

    protected static function booted(): void
    {
        static::saving(function (User $user) {
            if ($user->isDirty('is_active') && ! $user->isDirty('account_status')) {
                $user->account_status = $user->is_active ? 'active' : 'suspended';
            }
        });
    }

    public function isAdmin(): bool
    {
        return $this->role === self::ROLE_ADMIN;
    }

    public function isPetugas(): bool
    {
        return $this->role === self::ROLE_PETUGAS;
    }

    public function isUser(): bool
    {
        return $this->role === self::ROLE_USER;
    }

    public function hasRole(string ...$roles): bool
    {
        return in_array($this->role, $roles, true);
    }

    public function items()
    {
        return $this->hasMany(Item::class);
    }

    public function assignedItems()
    {
        return $this->hasMany(Item::class, 'assigned_officer_id');
    }

    public function claims()
    {
        return $this->hasMany(Claim::class);
    }

    public function foundReports()
    {
        return $this->hasMany(FoundReport::class, 'finder_id');
    }

    public function notifications()
    {
        return $this->hasMany(Notification::class);
    }
}
