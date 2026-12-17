<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureUserHasRole
{
    public function handle(Request $request, Closure $next, string ...$roles): Response
    {
        $user = $request->user();

        if (! $user) {
            if ($request->is('api/*') || $request->expectsJson()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Autentikasi diperlukan.',
                ], 401);
            }

            return redirect()->route('admin.login');
        }

        if (! $user->is_active) {
            if ($request->is('api/*') || $request->expectsJson()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Akun Anda dinonaktifkan oleh administrator.',
                    'code' => 'account_inactive',
                ], 403);
            }
            auth()->logout();

            return redirect()->route('admin.login')->withErrors([
                'email' => 'Akun Anda telah dinonaktifkan.',
            ]);
        }

        if (! empty($roles) && ! $user->hasRole(...$roles)) {
            if ($request->is('api/*') || $request->expectsJson()) {
                return response()->json([
                    'success' => false,
                    'message' => 'Anda tidak memiliki hak akses untuk tindakan ini.',
                ], 403);
            }
            abort(403, 'Akses ditolak. Halaman ini khusus untuk role yang berwenang.');
        }

        return $next($request);
    }
}
