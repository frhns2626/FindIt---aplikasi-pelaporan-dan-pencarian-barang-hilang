<?php

namespace App\Http\Controllers\Web;

use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use App\Models\Category;
use App\Models\Claim;
use App\Models\FoundReport;
use App\Models\Item;
use App\Models\Location;
use App\Models\User;
use App\Rules\WhatsAppNumber;
use App\Services\AccountManagementService;
use App\Services\ClaimWorkflowService;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class AdminDashboardController extends Controller
{
    public function index()
    {
        $stats = [
            'users_total' => User::count(),
            'users_user' => User::where('role', User::ROLE_USER)->count(),
            'users_petugas' => User::where('role', User::ROLE_PETUGAS)->count(),
            'users_admin' => User::where('role', User::ROLE_ADMIN)->count(),
            'users_pending' => User::where('account_status', 'pending')->count(),
            'items_total' => Item::count(),
            'items_aktif' => Item::where('status', Item::STATUS_AKTIF)->count(),
            'items_terverifikasi' => Item::where('status', Item::STATUS_TERVERIFIKASI)->count(),
            'items_ditutup' => Item::where('status', Item::STATUS_DITUTUP)->count(),
            'items_flagged' => Item::where('is_flagged', true)->count(),
            'claims_pending' => Claim::where('status', Claim::STATUS_MENUNGGU)->count(),
            'found_pending' => FoundReport::where('status', FoundReport::STATUS_MENUNGGU)->count(),
        ];

        $pendingUsers = User::where('account_status', 'pending')
            ->latest()
            ->take(8)
            ->get();

        $recentItems = Item::with(['user', 'assignedOfficer', 'category', 'location'])
            ->latest()
            ->take(8)
            ->get();

        $flaggedItems = Item::with(['user', 'category', 'location'])
            ->where('is_flagged', true)
            ->latest()
            ->take(5)
            ->get();

        return view('admin.dashboard', compact('stats', 'pendingUsers', 'recentItems', 'flaggedItems'));
    }

    public function items(Request $request)
    {
        $query = Item::with(['user', 'assignedOfficer', 'category', 'location'])
            ->withApprovedSubmissions()
            ->withCount(['claims', 'foundReports']);

        if ($request->filled('search')) {
            $s = $request->string('search')->trim()->toString();
            $query->where(function ($q) use ($s) {
                $q->where('title', 'like', "%{$s}%")
                    ->orWhere('description', 'like', "%{$s}%")
                    ->orWhereHas('user', function ($uq) use ($s) {
                        $uq->where('name', 'like', "%{$s}%")
                            ->orWhere('email', 'like', "%{$s}%");
                    });
            });
        }

        if ($request->filled('type') && in_array($request->type, [Item::TYPE_HILANG, Item::TYPE_DITEMUKAN], true)) {
            $query->where('type', $request->type);
        }

        if ($request->filled('status') && in_array($request->status, Item::STATUSES, true)) {
            $query->where('status', $request->status);
        }

        if ($request->get('flagged') === '1') {
            $query->where('is_flagged', true);
        }

        $items = $query->latest()->paginate(15)->withQueryString();
        $officers = User::where('role', User::ROLE_PETUGAS)->where('is_active', true)->orderBy('name')->get();
        $tabCounts = [
            'all' => Item::count(),
            'hilang' => Item::where('type', Item::TYPE_HILANG)->count(),
            'ditemukan' => Item::where('type', Item::TYPE_DITEMUKAN)->count(),
            'flagged' => Item::where('is_flagged', true)->count(),
        ];

        return view('admin.items', compact('items', 'officers', 'tabCounts'));
    }

    public function showItem(Item $item)
    {
        $item->load([
            'category',
            'location',
            'images',
            'user',
            'assignedOfficer',
            'claims.user',
            'foundReports.finder',
        ]);

        return view('admin.item_detail', compact('item'));
    }

    public function showClaimProof(Claim $claim)
    {
        if (! $claim->proof_image || ! Storage::disk('local')->exists($claim->proof_image)) {
            abort(404, 'File bukti klaim tidak ditemukan.');
        }

        return response()->file(Storage::disk('local')->path($claim->proof_image));
    }

    public function showFoundProof(FoundReport $foundReport)
    {
        if (! $foundReport->proof_image || ! Storage::disk('local')->exists($foundReport->proof_image)) {
            abort(404, 'File bukti temuan tidak ditemukan.');
        }

        return response()->file(Storage::disk('local')->path($foundReport->proof_image));
    }

    public function assignOfficer(Request $request, Item $item)
    {
        $validated = $request->validate([
            'assigned_officer_id' => [
                'nullable',
                Rule::exists('users', 'id')->where(fn ($q) => $q->where('role', User::ROLE_PETUGAS)->where('is_active', true)),
            ],
            'is_entrusted' => ['nullable', 'boolean'],
        ]);

        $officerId = $validated['assigned_officer_id'] ?? null;

        DB::transaction(function () use ($item, $officerId, $request) {
            $lockedItem = Item::whereKey($item->id)->lockForUpdate()->firstOrFail();
            if ($officerId && (
                $lockedItem->claims()->where('user_id', $officerId)
                    ->whereIn('status', [Claim::STATUS_MENUNGGU, Claim::STATUS_DISETUJUI])->exists()
                || $lockedItem->foundReports()->where('finder_id', $officerId)
                    ->whereIn('status', [FoundReport::STATUS_MENUNGGU, FoundReport::STATUS_DISETUJUI])->exists()
            )) {
                throw ValidationException::withMessages([
                    'assigned_officer_id' => 'Petugas memiliki pengajuan aktif pada laporan ini. Pilih petugas lain atau batalkan pengajuannya terlebih dahulu.',
                ]);
            }
            $lockedItem->update([
                'assigned_officer_id' => $officerId,
                'is_entrusted' => $officerId ? $request->boolean('is_entrusted', true) : false,
            ]);
            AuditLog::record('item.officer_assigned', $lockedItem, ['officer_id' => $officerId]);
        }, 3);

        return back()->with('success', 'Penugasan petugas berhasil diperbarui.');
    }

    public function toggleFlag(Request $request, Item $item)
    {
        $validated = $request->validate([
            'moderation_note' => ['nullable', 'string', 'max:500'],
        ]);

        $nextFlag = ! $item->is_flagged;
        $item->update([
            'is_flagged' => $nextFlag,
            'moderation_note' => $validated['moderation_note'] ?? $item->moderation_note,
        ]);

        AuditLog::record('item.moderated', $item, ['flagged' => $nextFlag, 'reason' => $validated['moderation_note'] ?? null]);

        return back()->with('success', $nextFlag ? 'Laporan ditandai bermasalah.' : 'Tanda bermasalah dihapus.');
    }

    public function closeItem(Request $request, Item $item, ClaimWorkflowService $workflow)
    {
        if ($item->status !== Item::STATUS_DITUTUP) {
            $workflow->closeItem($request->user(), $item, 'Ditutup oleh Admin lewat dashboard.');
        }

        return back()->with('success', "Laporan '{$item->title}' berhasil ditutup.");
    }

    public function destroyItem(Request $request, Item $item, ClaimWorkflowService $workflow)
    {
        $workflow->deleteItem($request->user(), $item);

        return back()->with('success', 'Laporan berhasil dihapus.');
    }

    public function master()
    {
        $categories = Category::withCount('items')->orderBy('id')->get();
        $locations = Location::withCount('items')->orderBy('id')->get();

        return view('admin.master', compact('categories', 'locations'));
    }

    public function storeCategory(Request $request)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:100', 'unique:categories,name'],
            'icon' => ['nullable', 'string', 'max:50'],
        ]);

        $slug = Str::slug($validated['name']);
        if ($slug === '' || Category::where('slug', $slug)->exists()) {
            return back()->withInput()->withErrors(['name' => 'Nama kategori menghasilkan slug kosong atau sudah digunakan. Gunakan nama lain.']);
        }
        try {
            Category::create([
                'name' => $validated['name'],
                'slug' => $slug,
                'icon' => $validated['icon'] ?? 'tag',
            ]);
        } catch (UniqueConstraintViolationException $e) {
            return back()->withInput()->withErrors(['name' => 'Kategori sudah dibuat oleh permintaan lain.']);
        }

        return back()->with('success', 'Kategori berhasil ditambahkan.');
    }

    public function destroyCategory(Category $category)
    {
        if ($category->items()->exists()) {
            return back()->withErrors(['master' => 'Kategori tidak dapat dihapus karena masih digunakan oleh laporan.']);
        }

        $category->delete();

        return back()->with('success', 'Kategori berhasil dihapus.');
    }

    public function storeLocation(Request $request)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:150', 'unique:locations,name'],
            'campus_zone' => ['nullable', 'string', 'max:100'],
        ]);

        Location::create($validated);

        return back()->with('success', 'Lokasi berhasil ditambahkan.');
    }

    public function destroyLocation(Location $location)
    {
        if ($location->items()->exists()) {
            return back()->withErrors(['master' => 'Lokasi tidak dapat dihapus karena masih digunakan oleh laporan.']);
        }

        $location->delete();

        return back()->with('success', 'Lokasi berhasil dihapus.');
    }

    public function users(Request $request)
    {
        $query = User::withCount(['items', 'claims', 'foundReports']);

        if ($request->filled('search')) {
            $s = $request->string('search')->trim()->toString();
            $query->where(function ($q) use ($s) {
                $q->where('name', 'like', "%{$s}%")
                    ->orWhere('email', 'like', "%{$s}%");
            });
        }

        if ($request->filled('role') && in_array($request->role, User::ROLES, true)) {
            $query->where('role', $request->role);
        }

        if ($request->get('status') === 'pending') {
            $query->where('account_status', 'pending');
        } elseif ($request->get('status') === 'active') {
            $query->where('is_active', true);
        }

        $users = $query->orderBy('is_active')->orderByDesc('id')->paginate(15)->withQueryString();
        $userCounts = [
            'all' => User::count(),
            'pending' => User::where('account_status', 'pending')->count(),
            'active' => User::where('is_active', true)->count(),
            'petugas' => User::where('role', User::ROLE_PETUGAS)->count(),
            'admin' => User::where('role', User::ROLE_ADMIN)->count(),
        ];

        return view('admin.users', compact('users', 'userCounts'));
    }

    public function storeUser(Request $request)
    {
        $validated = $request->validate([
            'name' => ['required', 'string', 'max:255'],
            'email' => ['required', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'string', 'min:8'],
            'phone_number' => ['nullable', 'string', 'max:15', new WhatsAppNumber],
            'role' => ['required', Rule::in(User::ROLES)],
        ]);

        User::create([
            'name' => trim($validated['name']),
            'email' => strtolower(trim($validated['email'])),
            'password' => Hash::make($validated['password']),
            'phone_number' => $validated['phone_number'] ?? null,
            'role' => $validated['role'],
            'is_active' => true,
            'avatar' => 'https://ui-avatars.com/api/?name='.urlencode(trim($validated['name'])).'&background=26796F&color=fff',
        ]);

        return back()->with('success', "Akun {$validated['name']} ({$validated['role']}) berhasil dibuat.");
    }

    public function updateUserRole(Request $request, User $user)
    {
        $validated = $request->validate([
            'role' => ['required', Rule::in(User::ROLES)],
        ]);

        if ($user->id === $request->user()->id && $validated['role'] !== User::ROLE_ADMIN) {
            return back()->withErrors(['user' => 'Anda tidak dapat menurunkan role akun Anda sendiri.']);
        }

        DB::transaction(function () use ($user, $validated) {
            if ($validated['role'] !== User::ROLE_PETUGAS) {
                app(AccountManagementService::class)->releaseAssignments($user);
            }
            $oldRole = $user->role;
            $user->update(['role' => $validated['role']]);
            AuditLog::record('account.role_changed', $user, ['from' => $oldRole, 'to' => $user->role]);
        }, 3);

        return back()->with('success', "Role {$user->name} diubah menjadi {$validated['role']}.");
    }

    public function toggleUserActive(Request $request, User $user)
    {
        if ($user->id === $request->user()->id) {
            return back()->withErrors(['user' => 'Anda tidak dapat menonaktifkan akun Anda sendiri.']);
        }

        $nextActive = ! $user->is_active;
        $validated = $request->validate(['status_reason' => ['nullable', 'string', 'max:500']]);
        DB::transaction(function () use ($user, $nextActive, $validated) {
            if (! $nextActive) {
                app(AccountManagementService::class)->releaseAssignments($user);
                $user->tokens()->delete();
                DB::table('sessions')->where('user_id', $user->id)->delete();
            }
            $user->update([
                'is_active' => $nextActive,
                'account_status' => $nextActive ? 'active' : 'suspended',
                'status_reason' => $validated['status_reason'] ?? null,
            ]);
            AuditLog::record('account.status_changed', $user, ['status' => $user->account_status, 'reason' => $user->status_reason]);
        }, 3);

        return back()->with('success', 'Status aktif pengguna diperbarui.');
    }

    public function resetUserPassword(Request $request, User $user)
    {
        $validated = $request->validate([
            'password' => ['required', 'string', 'min:8'],
        ]);

        $user->update(['password' => Hash::make($validated['password']), 'remember_token' => Str::random(60)]);

        $user->tokens()->delete();

        DB::table('sessions')->where('user_id', $user->id)->delete();
        AuditLog::record('account.password_reset', $user);

        return back()->with('success', "Password akun {$user->name} berhasil direset.");
    }

    public function rejectUser(Request $request, User $user)
    {
        $validated = $request->validate(['status_reason' => ['required', 'string', 'max:500']]);
        if ($user->account_status !== 'pending' || $user->id === $request->user()->id) {
            return back()->withErrors(['user' => 'Hanya pendaftaran menunggu yang dapat ditolak.']);
        }
        $user->update(['is_active' => false, 'account_status' => 'rejected', 'status_reason' => $validated['status_reason']]);
        AuditLog::record('account.registration_rejected', $user, ['reason' => $user->status_reason]);

        return back()->with('success', 'Pendaftaran ditolak dengan alasan yang dicatat.');
    }

    public function auditLogs()
    {
        $logs = AuditLog::latest('id')->paginate(30);

        return view('admin.audit', compact('logs'));
    }

    public function destroyUser(Request $request, User $user)
    {
        if ($user->id === $request->user()->id) {
            return back()->withErrors(['user' => 'Anda tidak dapat menghapus akun Anda sendiri.']);
        }

        $name = $user->name;

        app(AccountManagementService::class)->delete($user);

        return back()->with('success', "Akun {$name} berhasil dihapus.");
    }
}
