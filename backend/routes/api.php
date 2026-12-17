<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CategoryController;
use App\Http\Controllers\Api\ClaimController;
use App\Http\Controllers\Api\FoundReportController;
use App\Http\Controllers\Api\HealthController;
use App\Http\Controllers\Api\ItemController;
use App\Http\Controllers\Api\LocationController;
use App\Http\Controllers\Api\NotificationController;
use App\Http\Controllers\Api\PasswordRecoveryController;
use App\Http\Controllers\Api\ProfileController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API Routes - FindIt Campus Lost & Found
|--------------------------------------------------------------------------
*/

Route::get('/health', HealthController::class);

// Public Authentication (with login & register rate limits)
Route::post('/forgot-password', [PasswordRecoveryController::class, 'sendLink'])->middleware('throttle:recovery');
Route::post('/reset-password', [PasswordRecoveryController::class, 'reset'])->middleware('throttle:recovery');
Route::post('/register', [AuthController::class, 'register'])->middleware('throttle:register');
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:login');

// Public Master Data & Feeds (tanpa data pribadi / bukti / nomor kontak)
Route::get('/categories', [CategoryController::class, 'index']);
Route::get('/locations', [LocationController::class, 'index']);
Route::get('/items/home-feed', [ItemController::class, 'homeFeed']);
Route::get('/items', [ItemController::class, 'index']);
Route::get('/items/{id}', [ItemController::class, 'show']);

// Protected Routes (Sanctum)
Route::middleware(['auth:sanctum', 'role'])->group(function () {
    // Auth & Profile
    Route::get('/user', [AuthController::class, 'me']);
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/user/profile', [ProfileController::class, 'show']);
    Route::post('/user/profile', [ProfileController::class, 'update']);
    Route::post('/user/change-password', [ProfileController::class, 'changePassword']);

    // Items CRUD & Handover Closure
    Route::post('/items', [ItemController::class, 'store']);
    Route::put('/items/{id}', [ItemController::class, 'update']);
    Route::delete('/items/{id}', [ItemController::class, 'destroy']);
    Route::post('/items/{id}/close', [ItemController::class, 'close']);

    // Claims ("Ajukan Klaim" untuk barang ditemukan)
    Route::post('/items/{id}/claims', [ClaimController::class, 'store'])->middleware('throttle:claims');
    Route::patch('/claims/{id}/status', [ClaimController::class, 'updateStatus']);
    Route::patch('/claims/{id}/cancel', [ClaimController::class, 'cancel']);
    Route::get('/claims/{id}/proof-image', [ClaimController::class, 'showProof']);

    // Found Reports ("Saya Menemukan Barang Ini" untuk barang hilang)
    Route::post('/items/{id}/found-reports', [FoundReportController::class, 'store'])->middleware('throttle:claims');
    Route::patch('/found-reports/{id}/status', [FoundReportController::class, 'updateStatus']);
    Route::patch('/found-reports/{id}/cancel', [FoundReportController::class, 'cancel']);
    Route::get('/found-reports/{id}/proof-image', [FoundReportController::class, 'showProof']);

    // History
    Route::get('/user/my-reports', [ClaimController::class, 'myReports']);
    Route::get('/user/my-claims', [ClaimController::class, 'myClaims']);
    Route::get('/user/my-found-reports', [FoundReportController::class, 'myFoundReports']);

    // Notifications
    Route::get('/notifications/unread-count', [NotificationController::class, 'unreadCount']);
    Route::get('/notifications', [NotificationController::class, 'index']);
    Route::put('/notifications/{id}/read', [NotificationController::class, 'markAsRead']);
    Route::put('/notifications/read-all', [NotificationController::class, 'markAllAsRead']);
});
