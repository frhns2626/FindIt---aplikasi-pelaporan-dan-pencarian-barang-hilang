<?php

namespace App\Services;

use App\Models\AuditLog;
use App\Models\Claim;
use App\Models\FoundReport;
use App\Models\Item;
use App\Models\Notification;
use App\Models\User;
use App\Rules\WhatsAppNumber;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\ValidationException;

class ClaimWorkflowService
{
    public function submitClaim(
        User $claimant,
        Item $item,
        string $proofDescription,
        ?UploadedFile $proofImage = null
    ): Claim {
        $storedPath = $proofImage
            ? Storage::disk('local')->putFile('claims', $proofImage)
            : null;

        if ($proofImage && ! $storedPath) {
            abort(503, 'Bukti belum dapat disimpan. Silakan coba lagi.');
        }

        try {
            return DB::transaction(function () use ($claimant, $item, $proofDescription, $storedPath) {
                $lockedItem = Item::whereKey($item->id)->lockForUpdate()->firstOrFail();

                if ($lockedItem->type !== Item::TYPE_DITEMUKAN) {
                    throw ValidationException::withMessages([
                        'item' => ['Klaim kepemilikan hanya berlaku untuk laporan barang ditemukan.'],
                    ]);
                }

                if ($lockedItem->isManagedBy($claimant)) {
                    throw ValidationException::withMessages([
                        'item' => ['Anda tidak dapat mengklaim laporan yang Anda buat atau kelola sendiri.'],
                    ]);
                }

                if ($lockedItem->status !== Item::STATUS_AKTIF || $lockedItem->is_flagged) {
                    throw ValidationException::withMessages([
                        'item' => ['Barang ini sudah terverifikasi, ditutup, atau tidak aktif untuk diklaim.'],
                    ]);
                }

                $hasActiveClaim = Claim::where('item_id', $lockedItem->id)
                    ->where('user_id', $claimant->id)
                    ->whereIn('status', [Claim::STATUS_MENUNGGU, Claim::STATUS_DISETUJUI])
                    ->exists();

                if ($hasActiveClaim) {
                    throw ValidationException::withMessages([
                        'claim' => ['Anda sudah memiliki pengajuan klaim aktif untuk barang ini.'],
                    ]);
                }

                $claim = Claim::create([
                    'item_id' => $lockedItem->id,
                    'user_id' => $claimant->id,
                    'proof_description' => $proofDescription,
                    'proof_image' => $storedPath,
                    'status' => Claim::STATUS_MENUNGGU,
                ]);

                $this->notifyItemHandlers(
                    $lockedItem,
                    'Pengajuan Klaim Baru',
                    "{$claimant->name} mengajukan klaim untuk '{$lockedItem->title}'. Periksa bukti kepemilikannya.",
                    'reminder'
                );

                return $claim->load(['user', 'item.user']);
            }, 3);
        } catch (\Throwable $e) {
            if ($storedPath) {
                Storage::disk('local')->delete($storedPath);
            }
            throw $e;
        }
    }

    public function decideClaim(
        User $actor,
        Claim $claim,
        string $status,
        ?string $notes = null
    ): Claim {
        return DB::transaction(function () use ($actor, $claim, $status, $notes) {
            $lockedItem = Item::whereKey($claim->item_id)->lockForUpdate()->firstOrFail();
            $lockedClaim = Claim::whereKey($claim->id)->lockForUpdate()->firstOrFail();
            $lockedClaim->setRelation('item', $lockedItem);
            Gate::forUser($actor->fresh())->authorize('decide', $lockedClaim);
            if ($lockedItem->is_flagged) {
                throw ValidationException::withMessages(['item' => 'Laporan sedang ditahan untuk moderasi Admin.']);
            }

            if ($lockedClaim->status !== Claim::STATUS_MENUNGGU) {
                throw ValidationException::withMessages([
                    'status' => ['Klaim ini sudah diproses sebelumnya.'],
                ]);
            }

            if ($status === Claim::STATUS_DISETUJUI) {
                $this->requireHandoffContacts($lockedItem, $lockedClaim->user);
                $alreadyApproved = Claim::where('item_id', $lockedItem->id)
                    ->where('status', Claim::STATUS_DISETUJUI)
                    ->exists();

                if ($alreadyApproved || $lockedItem->status !== Item::STATUS_AKTIF) {
                    throw ValidationException::withMessages([
                        'status' => ['Sudah ada klaim yang disetujui atau barang tidak lagi aktif.'],
                    ]);
                }

                $lockedClaim->update([
                    'status' => Claim::STATUS_DISETUJUI,
                    'notes' => $notes,
                    'decided_by' => $actor->id,
                    'decided_at' => now(),
                ]);

                // Set status laporan ke 'terverifikasi' — laporan TIDAK otomatis ditutup sampai serah terima fisik selesai
                $lockedItem->update([
                    'status' => Item::STATUS_TERVERIFIKASI,
                ]);

                // Tolak klaim lain yang masih menunggu untuk barang yang sama
                $others = Claim::where('item_id', $lockedItem->id)
                    ->where('id', '!=', $lockedClaim->id)
                    ->where('status', Claim::STATUS_MENUNGGU)
                    ->get();

                foreach ($others as $other) {
                    $other->update([
                        'status' => Claim::STATUS_DITOLAK,
                        'notes' => 'Klaim lain untuk barang ini telah disetujui.',
                        'decided_by' => $actor->id, 'decided_at' => now(),
                    ]);

                    Notification::create([
                        'user_id' => $other->user_id,
                        'title' => 'Status Klaim',
                        'message' => "Pengajuan klaim Anda untuk '{$lockedItem->title}' ditolak karena klaim lain telah disetujui.",
                        'type' => 'claim_status',
                        'reference_id' => $lockedItem->id,
                        'is_read' => false,
                    ]);
                }

                Notification::create([
                    'user_id' => $lockedClaim->user_id,
                    'title' => 'Klaim Disetujui',
                    'message' => "Klaim Anda untuk '{$lockedItem->title}' disetujui! Tombol WhatsApp kini aktif untuk mengatur serah terima.",
                    'type' => 'claim_status',
                    'reference_id' => $lockedItem->id,
                    'is_read' => false,
                ]);
            } else {
                $lockedClaim->update([
                    'status' => Claim::STATUS_DITOLAK,
                    'notes' => $notes,
                    'decided_by' => $actor->id,
                    'decided_at' => now(),
                ]);

                Notification::create([
                    'user_id' => $lockedClaim->user_id,
                    'title' => 'Klaim Ditolak',
                    'message' => "Pengajuan klaim Anda untuk '{$lockedItem->title}' belum disetujui pelapor.",
                    'type' => 'claim_status',
                    'reference_id' => $lockedItem->id,
                    'is_read' => false,
                ]);
            }

            AuditLog::record('claim.decided', $lockedClaim, ['status' => $status], $actor);

            return $lockedClaim->fresh(['user', 'item.user', 'item.assignedOfficer']);
        }, 3);
    }

    public function cancelClaim(User $actor, Claim $claim): Claim
    {
        return DB::transaction(function () use ($actor, $claim) {
            Item::whereKey($claim->item_id)->lockForUpdate()->firstOrFail();
            $lockedClaim = Claim::whereKey($claim->id)->lockForUpdate()->firstOrFail();

            if ($lockedClaim->status !== Claim::STATUS_MENUNGGU) {
                throw ValidationException::withMessages([
                    'status' => ['Hanya klaim berstatus menunggu yang dapat dibatalkan.'],
                ]);
            }

            $lockedClaim->update([
                'status' => Claim::STATUS_DIBATALKAN,
                'notes' => 'Dibatalkan oleh pengklaim.',
                'decided_by' => $actor->id, 'decided_at' => now(),
            ]);

            return $lockedClaim->fresh(['user', 'item.user']);
        }, 3);
    }

    public function submitFoundReport(
        User $finder,
        Item $item,
        array $data,
        ?UploadedFile $proofImage = null
    ): FoundReport {
        $storedPath = $proofImage
            ? Storage::disk('local')->putFile('found_reports', $proofImage)
            : null;

        if ($proofImage && ! $storedPath) {
            abort(503, 'Bukti belum dapat disimpan. Silakan coba lagi.');
        }

        try {
            return DB::transaction(function () use ($finder, $item, $data, $storedPath) {
                $lockedItem = Item::whereKey($item->id)->lockForUpdate()->firstOrFail();

                if ($lockedItem->type !== Item::TYPE_HILANG) {
                    throw ValidationException::withMessages([
                        'item' => ['Laporan temuan hanya berlaku untuk laporan barang hilang.'],
                    ]);
                }

                if ($lockedItem->isManagedBy($finder)) {
                    throw ValidationException::withMessages([
                        'item' => ['Anda tidak dapat mengirim laporan temuan pada laporan yang Anda buat atau kelola sendiri.'],
                    ]);
                }

                if ($lockedItem->status !== Item::STATUS_AKTIF || $lockedItem->is_flagged) {
                    throw ValidationException::withMessages([
                        'item' => ['Laporan barang hilang ini sudah terverifikasi, ditutup, atau tidak aktif.'],
                    ]);
                }

                if (Carbon::parse($data['found_date'])->lt($lockedItem->incident_date)) {
                    throw ValidationException::withMessages(['found_date' => 'Tanggal temuan tidak boleh mendahului tanggal kehilangan.']);
                }
                $hasActive = FoundReport::where('item_id', $lockedItem->id)
                    ->where('finder_id', $finder->id)
                    ->whereIn('status', [FoundReport::STATUS_MENUNGGU, FoundReport::STATUS_DISETUJUI])
                    ->exists();

                if ($hasActive) {
                    throw ValidationException::withMessages([
                        'found_report' => ['Anda sudah mengirim laporan temuan aktif untuk barang ini.'],
                    ]);
                }

                $foundReport = FoundReport::create([
                    'item_id' => $lockedItem->id,
                    'finder_id' => $finder->id,
                    'found_location' => $data['found_location'],
                    'found_date' => $data['found_date'],
                    'description' => $data['description'],
                    'proof_image' => $storedPath,
                    'status' => FoundReport::STATUS_MENUNGGU,
                ]);

                $this->notifyItemHandlers(
                    $lockedItem,
                    'Informasi Barang Ditemukan',
                    "{$finder->name} melaporkan menemukan '{$lockedItem->title}'. Periksa kecocokan bukti temuannya.",
                    'reminder'
                );

                return $foundReport->load(['finder', 'item.user']);
            }, 3);
        } catch (\Throwable $e) {
            if ($storedPath) {
                Storage::disk('local')->delete($storedPath);
            }
            throw $e;
        }
    }

    public function decideFoundReport(
        User $actor,
        FoundReport $foundReport,
        string $status,
        ?string $notes = null
    ): FoundReport {
        return DB::transaction(function () use ($actor, $foundReport, $status, $notes) {
            $lockedItem = Item::whereKey($foundReport->item_id)->lockForUpdate()->firstOrFail();
            $lockedReport = FoundReport::whereKey($foundReport->id)->lockForUpdate()->firstOrFail();
            $lockedReport->setRelation('item', $lockedItem);
            Gate::forUser($actor->fresh())->authorize('decide', $lockedReport);
            if ($lockedItem->is_flagged) {
                throw ValidationException::withMessages(['item' => 'Laporan sedang ditahan untuk moderasi Admin.']);
            }

            if ($lockedReport->status !== FoundReport::STATUS_MENUNGGU) {
                throw ValidationException::withMessages([
                    'status' => ['Laporan temuan ini sudah diproses sebelumnya.'],
                ]);
            }

            if ($status === FoundReport::STATUS_DISETUJUI) {
                $this->requireHandoffContacts($lockedItem, $lockedReport->finder);
                $alreadyApproved = FoundReport::where('item_id', $lockedItem->id)
                    ->where('status', FoundReport::STATUS_DISETUJUI)
                    ->exists();

                if ($alreadyApproved || $lockedItem->status !== Item::STATUS_AKTIF) {
                    throw ValidationException::withMessages([
                        'status' => ['Sudah ada temuan yang disetujui atau barang tidak lagi aktif.'],
                    ]);
                }

                $lockedReport->update([
                    'status' => FoundReport::STATUS_DISETUJUI,
                    'notes' => $notes,
                    'decided_by' => $actor->id,
                    'decided_at' => now(),
                ]);

                $lockedItem->update([
                    'status' => Item::STATUS_TERVERIFIKASI,
                ]);

                $others = FoundReport::where('item_id', $lockedItem->id)
                    ->where('id', '!=', $lockedReport->id)
                    ->where('status', FoundReport::STATUS_MENUNGGU)
                    ->get();

                foreach ($others as $other) {
                    $other->update([
                        'status' => FoundReport::STATUS_DITOLAK,
                        'notes' => 'Informasi temuan lain telah dikonfirmasi oleh pembuat laporan.',
                        'decided_by' => $actor->id, 'decided_at' => now(),
                    ]);

                    Notification::create([
                        'user_id' => $other->finder_id,
                        'title' => 'Status Laporan Temuan',
                        'message' => "Laporan temuan Anda untuk '{$lockedItem->title}' ditutup karena temuan lain telah dikonfirmasi.",
                        'type' => 'claim_status',
                        'reference_id' => $lockedItem->id,
                        'is_read' => false,
                    ]);
                }

                Notification::create([
                    'user_id' => $lockedReport->finder_id,
                    'title' => 'Temuan Dikonfirmasi',
                    'message' => "Pembuat laporan mengonfirmasi temuan Anda untuk '{$lockedItem->title}'. Tombol WhatsApp kini aktif untuk serah terima.",
                    'type' => 'claim_status',
                    'reference_id' => $lockedItem->id,
                    'is_read' => false,
                ]);
            } else {
                $lockedReport->update([
                    'status' => FoundReport::STATUS_DITOLAK,
                    'notes' => $notes,
                    'decided_by' => $actor->id,
                    'decided_at' => now(),
                ]);

                Notification::create([
                    'user_id' => $lockedReport->finder_id,
                    'title' => 'Temuan Ditolak',
                    'message' => "Laporan temuan Anda untuk '{$lockedItem->title}' belum cocok dengan barang yang hilang.",
                    'type' => 'claim_status',
                    'reference_id' => $lockedItem->id,
                    'is_read' => false,
                ]);
            }

            AuditLog::record('found_report.decided', $lockedReport, ['status' => $status], $actor);

            return $lockedReport->fresh(['finder', 'item.user', 'item.assignedOfficer']);
        }, 3);
    }

    public function cancelFoundReport(User $actor, FoundReport $foundReport): FoundReport
    {
        return DB::transaction(function () use ($actor, $foundReport) {
            Item::whereKey($foundReport->item_id)->lockForUpdate()->firstOrFail();
            $lockedReport = FoundReport::whereKey($foundReport->id)->lockForUpdate()->firstOrFail();

            if ($lockedReport->status !== FoundReport::STATUS_MENUNGGU) {
                throw ValidationException::withMessages([
                    'status' => ['Hanya laporan temuan berstatus menunggu yang dapat dibatalkan.'],
                ]);
            }

            $lockedReport->update([
                'status' => FoundReport::STATUS_DIBATALKAN,
                'notes' => 'Dibatalkan oleh pengirim.',
                'decided_by' => $actor->id, 'decided_at' => now(),
            ]);

            return $lockedReport->fresh(['finder', 'item.user']);
        }, 3);
    }

    public function closeItem(User $actor, Item $item, ?string $notes = null): Item
    {
        return DB::transaction(function () use ($actor, $item, $notes) {
            $lockedItem = Item::whereKey($item->id)->lockForUpdate()->firstOrFail();

            Gate::forUser($actor->fresh())->authorize('close', $lockedItem);

            if ($lockedItem->status === Item::STATUS_DITUTUP) {
                throw ValidationException::withMessages([
                    'status' => ['Laporan ini sudah ditutup.'],
                ]);
            }

            if (! $lockedItem->isReadyToClose()) {
                throw ValidationException::withMessages([
                    'status' => ['Laporan hanya dapat ditutup setelah pengajuan disetujui dan serah terima selesai. Selesaikan moderasi jika laporan ditandai bermasalah.'],
                ]);
            }

            // Tutup klaim atau temuan yang masih menunggu agar konsisten
            Claim::where('item_id', $lockedItem->id)
                ->where('status', Claim::STATUS_MENUNGGU)
                ->update([
                    'status' => Claim::STATUS_DITOLAK,
                    'notes' => 'Laporan telah ditutup setelah serah terima.',
                    'decided_by' => $actor->id, 'decided_at' => now(),
                ]);

            FoundReport::where('item_id', $lockedItem->id)
                ->where('status', FoundReport::STATUS_MENUNGGU)
                ->update([
                    'status' => FoundReport::STATUS_DITOLAK,
                    'notes' => 'Laporan telah ditutup setelah serah terima.',
                    'decided_by' => $actor->id, 'decided_at' => now(),
                ]);

            $lockedItem->update([
                'status' => Item::STATUS_DITUTUP,
                'closed_at' => now(),
                'closed_by' => $actor->id,
                'moderation_note' => $notes ?: $lockedItem->moderation_note,
            ]);

            AuditLog::record('item.closed', $lockedItem, ['notes' => $notes], $actor);

            return $lockedItem->fresh(['category', 'location', 'images', 'user', 'assignedOfficer']);
        }, 3);
    }

    public function deleteItem(User $actor, Item $item): void
    {
        DB::transaction(function () use ($actor, $item) {
            // Serialize deletion with decisions and closure, using the current state.
            $lockedItem = Item::whereKey($item->id)->lockForUpdate()->firstOrFail();
            Gate::forUser($actor->fresh())->authorize('delete', $lockedItem);
            $lockedItem->delete();
        }, 3);
    }

    private function requireHandoffContacts(Item $item, ?User $counterparty): void
    {
        $handler = $item->handler();
        if (! $handler?->is_active || ! $counterparty?->is_active ||
            ! WhatsAppNumber::valid($handler->phone_number) || ! WhatsAppNumber::valid($counterparty->phone_number)) {
            throw ValidationException::withMessages([
                'phone_number' => 'Kedua pihak harus memiliki akun aktif dan nomor WhatsApp valid di Edit Profil sebelum persetujuan serah terima.',
            ]);
        }
    }

    private function notifyItemHandlers(Item $item, string $title, string $message, string $type): void
    {
        $recipientIds = array_values(array_unique(array_filter([
            $item->user_id,
            $item->assigned_officer_id,
        ])));

        foreach ($recipientIds as $recipientId) {
            Notification::create([
                'user_id' => $recipientId,
                'title' => $title,
                'message' => $message,
                'type' => $type,
                'reference_id' => $item->id,
                'is_read' => false,
            ]);
        }
    }
}
