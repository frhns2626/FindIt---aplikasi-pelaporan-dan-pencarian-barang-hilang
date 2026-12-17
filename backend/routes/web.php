<?php

use App\Http\Controllers\Api\PasswordRecoveryController;
use App\Http\Controllers\Web\AdminAuthController;
use App\Http\Controllers\Web\AdminDashboardController;
use Illuminate\Support\Facades\Route;

Route::get('/', function () {
    return redirect()->route('admin.login');
});

Route::get('/reset-password/{token}', [PasswordRecoveryController::class, 'form'])->name('password.reset');
Route::post('/reset-password', [PasswordRecoveryController::class, 'reset'])->middleware('throttle:recovery')->name('password.update');

Route::prefix('admin')->name('admin.')->group(function () {
    Route::get('/login', [AdminAuthController::class, 'showLoginForm'])->name('login');
    Route::post('/login', [AdminAuthController::class, 'login'])->middleware('throttle:login')->name('login.submit');

    Route::middleware(['auth', 'role:admin'])->group(function () {
        Route::post('/logout', [AdminAuthController::class, 'logout'])->name('logout');

        Route::get('/', [AdminDashboardController::class, 'index'])->name('dashboard');

        Route::get('/items', [AdminDashboardController::class, 'items'])->name('items.index');
        Route::get('/items/{item}', [AdminDashboardController::class, 'showItem'])->name('items.show');
        Route::post('/items/{item}/assign-officer', [AdminDashboardController::class, 'assignOfficer'])->name('items.assign');
        Route::post('/items/{item}/flag', [AdminDashboardController::class, 'toggleFlag'])->name('items.flag');
        Route::post('/items/{item}/close', [AdminDashboardController::class, 'closeItem'])->name('items.close');
        Route::delete('/items/{item}', [AdminDashboardController::class, 'destroyItem'])->name('items.destroy');
        Route::get('/claims/{claim}/proof-image', [AdminDashboardController::class, 'showClaimProof'])->name('claims.proof');
        Route::get('/found-reports/{foundReport}/proof-image', [AdminDashboardController::class, 'showFoundProof'])->name('found_reports.proof');

        Route::get('/master', [AdminDashboardController::class, 'master'])->name('master.index');
        Route::post('/categories', [AdminDashboardController::class, 'storeCategory'])->name('categories.store');
        Route::delete('/categories/{category}', [AdminDashboardController::class, 'destroyCategory'])->name('categories.destroy');
        Route::post('/locations', [AdminDashboardController::class, 'storeLocation'])->name('locations.store');
        Route::delete('/locations/{location}', [AdminDashboardController::class, 'destroyLocation'])->name('locations.destroy');

        Route::get('/audit', [AdminDashboardController::class, 'auditLogs'])->name('audit');
        Route::patch('/users/{user}/reject', [AdminDashboardController::class, 'rejectUser'])->name('users.reject');
        Route::get('/users', [AdminDashboardController::class, 'users'])->name('users.index');
        Route::post('/users', [AdminDashboardController::class, 'storeUser'])->name('users.store');
        Route::patch('/users/{user}/role', [AdminDashboardController::class, 'updateUserRole'])->name('users.role');
        Route::patch('/users/{user}/toggle-active', [AdminDashboardController::class, 'toggleUserActive'])->name('users.toggle');
        Route::patch('/users/{user}/reset-password', [AdminDashboardController::class, 'resetUserPassword'])->name('users.reset_password');
        Route::delete('/users/{user}', [AdminDashboardController::class, 'destroyUser'])->name('users.destroy');
    });
});
