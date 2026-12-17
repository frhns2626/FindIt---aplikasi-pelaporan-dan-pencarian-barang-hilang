<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Password;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class PasswordRecoveryController extends Controller
{
    public function sendLink(Request $request)
    {
        $validated = $request->validate(['email' => ['required', 'email', 'max:255']]);
        Password::sendResetLink(['email' => strtolower(trim($validated['email']))]);

        // Do not disclose whether an address belongs to a campus account.
        return response()->json(['success' => true, 'message' => 'Jika email terdaftar, tautan pemulihan password akan dikirim. Periksa inbox dan spam.']);
    }

    public function form(Request $request, string $token)
    {
        return view('auth.reset-password', ['token' => $token, 'email' => (string) $request->query('email', '')]);
    }

    public function reset(Request $request)
    {
        $validated = $request->validate([
            'email' => ['required', 'email', 'max:255'],
            'token' => ['required', 'string'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);
        $validated['email'] = strtolower(trim($validated['email']));
        $status = Password::reset($validated, function ($user, $password) {
            DB::transaction(function () use ($user, $password) {
                $user->forceFill(['password' => Hash::make($password), 'remember_token' => Str::random(60)])->save();
                $user->tokens()->delete();
                DB::table('sessions')->where('user_id', $user->id)->delete();
                AuditLog::record('account.password_recovered', $user);
            });
        });
        if ($status !== Password::PASSWORD_RESET) {
            throw ValidationException::withMessages(['email' => 'Tautan pemulihan tidak valid atau kedaluwarsa. Minta tautan baru.']);
        }

        return $request->expectsJson()
            ? response()->json(['success' => true, 'message' => 'Password diperbarui. Silakan login kembali.'])
            : back()->with('status', 'Password diperbarui. Silakan kembali ke aplikasi dan login.');
    }
}
