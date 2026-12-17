<?php

namespace App\Http\Resources;

use App\Models\Claim;
use App\Models\FoundReport;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ItemResource extends JsonResource
{
    private bool $includeDetails;

    public function __construct($resource, bool $includeDetails = false)
    {
        parent::__construct($resource);
        $this->includeDetails = $includeDetails;
    }

    public static function resolveMediaUrl(string $path): string
    {
        if (str_starts_with($path, 'http://') || str_starts_with($path, 'https://')) {
            return $path;
        }

        return url($path);
    }

    public function toArray(Request $request): array
    {
        $currentUser = auth('sanctum')->user() ?? $request->user();
        $isMyItem = $currentUser ? $this->user_id === $currentUser->id : false;
        $canManage = $currentUser ? $this->isManagedBy($currentUser) : false;

        $primaryImg = $this->relationLoaded('primaryImage') && $this->primaryImage
            ? $this->primaryImage
            : ($this->relationLoaded('images') ? $this->images->first() : null);

        $myClaim = null;
        if ($currentUser && ! $canManage && $this->relationLoaded('claims')) {
            $claimModel = $this->claims->where('user_id', $currentUser->id)->sortByDesc('id')->first();
            if ($claimModel) {
                $myClaim = (new ClaimResource($claimModel))->toArray($request);
            }
        }

        $myFoundReport = null;
        if ($currentUser && ! $canManage && $this->relationLoaded('foundReports')) {
            $foundModel = $this->foundReports->where('finder_id', $currentUser->id)->sortByDesc('id')->first();
            if ($foundModel) {
                $myFoundReport = (new FoundReportResource($foundModel))->toArray($request);
            }
        }

        $approvedClaim = $this->relationLoaded('claims')
            ? $this->claims->firstWhere('status', Claim::STATUS_DISETUJUI)
            : null;
        $approvedFound = $this->relationLoaded('foundReports')
            ? $this->foundReports->firstWhere('status', FoundReport::STATUS_DISETUJUI)
            : null;

        $isApprovedCounterparty = $currentUser && (
            ($approvedClaim && $approvedClaim->user_id === $currentUser->id) ||
            ($approvedFound && $approvedFound->finder_id === $currentUser->id)
        );

        // Nomor kontak penanggung jawab hanya terbuka untuk pihak yang sudah terverifikasi
        $handler = $this->resource->handler();
        $exposeHandlerPhone = $canManage || $isApprovedCounterparty;

        $claimsList = [];
        $foundReportsList = [];
        if ($this->includeDetails && $canManage) {
            if ($this->relationLoaded('claims')) {
                $claimsList = $this->claims
                    ->sortByDesc('id')
                    ->values()
                    ->map(fn ($claim) => (new ClaimResource($claim))->toArray($request))
                    ->all();
            }
            if ($this->relationLoaded('foundReports')) {
                $foundReportsList = $this->foundReports
                    ->sortByDesc('id')
                    ->values()
                    ->map(fn ($report) => (new FoundReportResource($report))->toArray($request))
                    ->all();
            }
        }

        $data = [
            'id' => $this->id,
            'title' => $this->title,
            'type' => $this->type,
            'status' => $this->status,
            'badge' => ucfirst($this->type),
            'is_entrusted' => (bool) $this->is_entrusted,
            'is_flagged' => (bool) $this->is_flagged,
            'category' => $this->category ? [
                'id' => $this->category->id,
                'name' => $this->category->name,
            ] : null,
            'category_name' => $this->category->name ?? 'Lainnya',
            'location' => $this->location ? [
                'id' => $this->location->id,
                'name' => $this->location->name,
            ] : null,
            'location_name' => $this->location->name ?? 'Kampus',
            'specific_location' => $this->specific_location,
            'incident_date' => $this->incident_date?->format('d M Y'),
            'date_formatted' => $this->incident_date?->format('d M'),
            'description' => $this->description,
            'image_url' => $primaryImg
                ? self::resolveMediaUrl($primaryImg->image_path)
                : url('/images/no-photo.png'),
            'is_my_item' => $isMyItem,
            'can_manage' => $canManage,
            'can_close' => $currentUser && $currentUser->can('close', $this->resource)
                && $this->resource->isReadyToClose(),
            'can_delete' => $currentUser ? $currentUser->can('delete', $this->resource) : false,
            'pending_claims_count' => $this->pending_claims_count ?? ($this->relationLoaded('claims')
                ? $this->claims->where('status', Claim::STATUS_MENUNGGU)->count()
                : 0),
            'pending_found_reports_count' => $this->pending_found_reports_count ?? ($this->relationLoaded('foundReports')
                ? $this->foundReports->where('status', FoundReport::STATUS_MENUNGGU)->count()
                : 0),
            'reporter' => $this->user ? [
                'id' => $this->user->id,
                'name' => $this->user->name,
                'avatar' => $this->user->avatar,
                'role' => $this->user->role,
                'phone_number' => $exposeHandlerPhone ? ($handler?->phone_number) : null,
            ] : null,
            'assigned_officer' => $this->assignedOfficer ? [
                'id' => $this->assignedOfficer->id,
                'name' => $this->assignedOfficer->name,
                'avatar' => $this->assignedOfficer->avatar,
            ] : null,
            'my_claim' => $myClaim,
            'my_found_report' => $myFoundReport,
        ];

        if ($this->includeDetails) {
            $data['images'] = $this->relationLoaded('images')
                ? $this->images->map(fn ($img) => [
                    'id' => $img->id,
                    'url' => self::resolveMediaUrl($img->image_path),
                    'is_primary' => $img->is_primary,
                ])->all()
                : [];
            $data['claims'] = $claimsList;
            $data['found_reports'] = $foundReportsList;
            $data['closed_at'] = $this->closed_at?->format('d M Y H:i');
        }

        return $data;
    }
}
