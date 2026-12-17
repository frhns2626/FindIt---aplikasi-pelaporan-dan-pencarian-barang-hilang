<?php

namespace App\Providers;

use App\Models\Claim;
use App\Models\FoundReport;
use App\Models\Item;
use App\Policies\ClaimPolicy;
use App\Policies\FoundReportPolicy;
use App\Policies\ItemPolicy;
use Illuminate\Auth\Notifications\ResetPassword;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        if (app()->environment('production') && str_starts_with(config('app.url'), 'https://')) {
            URL::forceScheme('https');
        }

        ResetPassword::createUrlUsing(fn ($user, $token) => rtrim(config('app.url'), '/').'/reset-password/'.rawurlencode($token).'?email='.rawurlencode($user->email)
        );

        Gate::policy(Item::class, ItemPolicy::class);
        Gate::policy(Claim::class, ClaimPolicy::class);
        Gate::policy(FoundReport::class, FoundReportPolicy::class);

        RateLimiter::for('login', function (Request $request) {
            $email = strtolower(trim((string) $request->input('email', '')));

            return [
                Limit::perMinute(5)->by('credentials:'.$email.'|'.$request->ip()),
                Limit::perMinute(30)->by('ip:'.$request->ip()),
            ];
        });

        RateLimiter::for('register', function (Request $request) {
            return Limit::perMinute(5)->by($request->ip());
        });

        RateLimiter::for('recovery', fn (Request $request) => Limit::perMinute(5)->by($request->ip()));

        RateLimiter::for('claims', function (Request $request) {
            return Limit::perMinute(10)->by((string) ($request->user()?->id ?: $request->ip()));
        });
    }
}
