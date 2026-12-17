<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\ChangePasswordRequest;
use App\Http\Requests\Api\UpdateProfileRequest;
use App\Http\Resources\ItemResource;
use App\Models\AuditLog;
use App\Services\MediaStorageService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class ProfileController extends Controller
{
    public function show(Request $request)
    {
        $user = $request->user();
        $totalReports = $user->items()->count();
        $totalClaims = $user->claims()->count();
        $totalFoundReports = $user->foundReports()->count();

        return response()->json([
            'success' => true,
            'data' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone_number' => $user->phone_number,
                'avatar' => $user->avatar ? ItemResource::resolveMediaUrl($user->avatar) : null,
                'role' => $user->role,
                'stats' => [
                    'total_reports' => $totalReports,
                    'total_claims' => $totalClaims,
                    'total_found_reports' => $totalFoundReports,
                ],
            ],
        ]);
    }

    public function update(UpdateProfileRequest $request)
    {
        $user = $request->user();
        $validated = $request->validated();

        if ($request->hasFile('avatar')) {
            $avatarPath = $request->file('avatar')->store('avatars', 'public');
            if (! $avatarPath) {
                abort(503, 'Foto profil belum dapat disimpan. Silakan coba lagi.');
            }
            $oldAvatar = $user->getRawOriginal('avatar');
            $user->avatar = '/storage/'.$avatarPath;
        }

        if (isset($validated['name'])) {
            $user->name = $validated['name'];
        }

        if (array_key_exists('phone_number', $validated)) {
            $user->phone_number = $validated['phone_number'];
        }

        try {
            $user->save();
        } catch (\Throwable $e) {
            if (isset($avatarPath)) {
                Storage::disk('public')->delete($avatarPath);
            }
            throw $e;
        }
        if (isset($oldAvatar)) {
            app(MediaStorageService::class)->deleteAfterCommit('public', $oldAvatar);
        }

        return response()->json([
            'success' => true,
            'message' => 'Profil berhasil diperbarui',
            'data' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone_number' => $user->phone_number,
                'avatar' => $user->avatar ? ItemResource::resolveMediaUrl($user->avatar) : null,
                'role' => $user->role,
            ],
        ]);
    }

    public function changePassword(ChangePasswordRequest $request)
    {
        $user = $request->user();
        $user->update([
            'password' => Hash::make($request->validated('password')),
            'remember_token' => Str::random(60),
        ]);

        $currentTokenId = $user->currentAccessToken()?->id;
        if ($currentTokenId) {
            $user->tokens()->where('id', '!=', $currentTokenId)->delete();
        }

        DB::table('sessions')->where('user_id', $user->id)->delete();
        AuditLog::record('account.password_changed', $user);

        return response()->json([
            'success' => true,
            'message' => 'Password berhasil diperbarui.',
        ]);
    }
}
