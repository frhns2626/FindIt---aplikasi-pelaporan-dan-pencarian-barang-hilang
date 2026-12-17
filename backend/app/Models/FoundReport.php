<?php

namespace App\Models;

use App\Services\MediaStorageService;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class FoundReport extends Model
{
    use HasFactory;

    public const STATUS_MENUNGGU = 'menunggu';

    public const STATUS_DISETUJUI = 'disetujui';

    public const STATUS_DITOLAK = 'ditolak';

    public const STATUS_DIBATALKAN = 'dibatalkan';

    protected $fillable = [
        'item_id',
        'finder_id',
        'found_location',
        'found_date',
        'description',
        'proof_image',
        'status',
        'notes',
        'decided_by',
        'decided_at',
    ];

    protected $casts = [
        'found_date' => 'date',
    ];

    protected static function booted(): void
    {
        static::deleting(function ($submission) {
            app(MediaStorageService::class)->deleteAfterCommit('local', $submission->proof_image);
        });
    }

    public function item()
    {
        return $this->belongsTo(Item::class);
    }

    public function finder()
    {
        return $this->belongsTo(User::class, 'finder_id');
    }
}
