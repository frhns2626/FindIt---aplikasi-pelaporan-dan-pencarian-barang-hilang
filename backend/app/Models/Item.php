<?php

namespace App\Models;

use App\Services\MediaStorageService;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Item extends Model
{
    use HasFactory;

    public const TYPE_HILANG = 'hilang';

    public const TYPE_DITEMUKAN = 'ditemukan';

    public const STATUS_AKTIF = 'aktif';

    public const STATUS_TERVERIFIKASI = 'terverifikasi';

    public const STATUS_DITUTUP = 'ditutup';

    public const STATUSES = [
        self::STATUS_AKTIF,
        self::STATUS_TERVERIFIKASI,
        self::STATUS_DITUTUP,
    ];

    protected $fillable = [
        'user_id',
        'assigned_officer_id',
        'is_entrusted',
        'category_id',
        'location_id',
        'type',
        'title',
        'description',
        'specific_location',
        'incident_date',
        'status',
        'is_flagged',
        'moderation_note',
        'closed_at',
        'closed_by',
    ];

    protected $casts = [
        'incident_date' => 'date',
        'is_entrusted' => 'boolean',
        'is_flagged' => 'boolean',
        'closed_at' => 'datetime',
    ];

    protected static function booted(): void
    {
        static::deleting(function (Item $item) {
            $media = app(MediaStorageService::class);
            foreach ($item->images()->pluck('image_path') as $path) {
                $media->deleteAfterCommit('public', $path);
            }
            foreach (['claims', 'foundReports'] as $relation) {
                foreach ($item->{$relation}()->pluck('proof_image') as $path) {
                    $media->deleteAfterCommit('local', $path);
                }
            }
            AuditLog::record('item.deleted', $item, ['title' => $item->title, 'status' => $item->status]);
        });
    }

    public function handler(): ?User
    {
        $officer = $this->assignedOfficer;

        return $officer && $officer->is_active && $officer->isPetugas() ? $officer : $this->user;
    }

    public function scopeFeed($query, ?User $viewer = null)
    {
        $query->with(['category', 'location', 'primaryImage', 'user', 'assignedOfficer'])
            ->withApprovedSubmissions()
            ->withCount([
                'claims as pending_claims_count' => fn ($q) => $q->where('status', Claim::STATUS_MENUNGGU),
                'foundReports as pending_found_reports_count' => fn ($q) => $q->where('status', FoundReport::STATUS_MENUNGGU),
            ]);
        if ($viewer) {
            $query->with([
                'claims' => fn ($q) => $q->where('user_id', $viewer->id)->with(['user', 'item.user', 'item.assignedOfficer', 'item.primaryImage', 'item.location', 'item.category']),
                'foundReports' => fn ($q) => $q->where('finder_id', $viewer->id)->with(['finder', 'item.user', 'item.assignedOfficer', 'item.primaryImage', 'item.location', 'item.category']),
            ]);
        }

        return $query;
    }

    public function scopeWithApprovedSubmissions($query)
    {
        return $query->withExists([
            'claims as has_approved_claim' => fn ($q) => $q->where('status', Claim::STATUS_DISETUJUI),
            'foundReports as has_approved_found_report' => fn ($q) => $q->where('status', FoundReport::STATUS_DISETUJUI),
        ]);
    }

    public function hasApprovedSubmission(): bool
    {
        return match ($this->type) {
            self::TYPE_DITEMUKAN => $this->hasApprovedClaim(),
            self::TYPE_HILANG => $this->hasApprovedFoundReport(),
            default => false,
        };
    }

    public function isAwaitingHandoff(): bool
    {
        return $this->status !== self::STATUS_DITUTUP && (
            $this->status === self::STATUS_TERVERIFIKASI
            || $this->hasApprovedClaim() || $this->hasApprovedFoundReport()
        );
    }

    public function isReadyToClose(): bool
    {
        return $this->status === self::STATUS_TERVERIFIKASI
            && ! $this->is_flagged && $this->hasApprovedSubmission();
    }

    private function hasApprovedClaim(): bool
    {
        return (bool) ($this->getAttribute('has_approved_claim')
            ?? $this->claims()->where('status', Claim::STATUS_DISETUJUI)->exists());
    }

    private function hasApprovedFoundReport(): bool
    {
        return (bool) ($this->getAttribute('has_approved_found_report')
            ?? $this->foundReports()->where('status', FoundReport::STATUS_DISETUJUI)->exists());
    }

    public function user()
    {
        return $this->belongsTo(User::class);
    }

    public function assignedOfficer()
    {
        return $this->belongsTo(User::class, 'assigned_officer_id');
    }

    public function closedByUser()
    {
        return $this->belongsTo(User::class, 'closed_by');
    }

    public function category()
    {
        return $this->belongsTo(Category::class);
    }

    public function location()
    {
        return $this->belongsTo(Location::class);
    }

    public function images()
    {
        return $this->hasMany(ItemImage::class);
    }

    public function primaryImage()
    {
        return $this->hasOne(ItemImage::class)->where('is_primary', true);
    }

    public function claims()
    {
        return $this->hasMany(Claim::class);
    }

    public function foundReports()
    {
        return $this->hasMany(FoundReport::class);
    }

    /**
     * Penanggung jawab laporan adalah pembuat laporan ATAU petugas yang ditugaskan.
     */
    public function isManagedBy(?User $user): bool
    {
        if (! $user || ! $user->is_active) {
            return false;
        }

        if ($this->user_id === $user->id) {
            return true;
        }

        return $user->isPetugas() && $this->assigned_officer_id === $user->id;
    }
}
