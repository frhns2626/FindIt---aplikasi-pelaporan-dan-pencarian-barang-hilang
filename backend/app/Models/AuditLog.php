<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class AuditLog extends Model
{
    protected $guarded = [];

    protected $casts = ['metadata' => 'array'];

    public static function record(string $event, Model $subject, array $metadata = [], ?User $actor = null): void
    {
        $actor ??= auth()->user();
        static::create([
            'event' => $event,
            'actor_id' => $actor?->id,
            'actor_name' => $actor?->name ?? 'System/CLI',
            'subject_type' => $subject->getMorphClass(),
            'subject_id' => $subject->getKey(),
            'metadata' => $metadata,
        ]);
    }
}
