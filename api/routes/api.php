<?php

use App\Http\Controllers\AdminController;
use App\Http\Controllers\AuthController;
use App\Http\Controllers\CategoryController;
use App\Http\Controllers\OrderController;
use App\Http\Controllers\ProductController;
use App\Http\Controllers\SettingController;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Facades\Storage;

Route::post('/register', [AuthController::class, 'register']);
Route::post('/login', [AuthController::class, 'login']);

// Publik (bisa dibuka tanpa login)
Route::get('/products', [ProductController::class, 'index']);
Route::get('/products/{product}', [ProductController::class, 'show']);
Route::get('/categories', [CategoryController::class, 'index']);
Route::get('/settings', [SettingController::class, 'show']);

// Menyajikan foto produk, bukti bayar, kategori, dan banner
Route::get('/files/{path}', function (string $path) {
    abort_unless(preg_match('#^(products|proofs|categories|banners)/[A-Za-z0-9._-]+$#', $path), 404);
    $file = Storage::disk('public')->path($path);
    abort_unless(is_file($file), 404);

    return response()->file($file);
})->where('path', '.*');

// HANYA UNTUK PERCOBAAN LOKAL: mengosongkan database lalu mengisi data awal.
// Hapus route ini sebelum aplikasi dipasang di server sungguhan.
Route::post('/dev/reset', function () {
    abort_unless(app()->environment('local'), 403, 'Hanya untuk lokal');
    Artisan::call('migrate:fresh', ['--seed' => true, '--force' => true]);

    return ['message' => 'Database direset ke data awal'];
});

Route::middleware('auth:sanctum')->group(function () {
    Route::get('/me', [AuthController::class, 'me']);
    Route::post('/logout', [AuthController::class, 'logout']);

    // Penjual
    Route::get('/my/products', [ProductController::class, 'mine']);
    Route::post('/products', [ProductController::class, 'store']);
    Route::get('/sales', [OrderController::class, 'sales']);
    Route::patch('/orders/{order}/ship', [OrderController::class, 'ship']);

    // Pembeli
    Route::get('/orders', [OrderController::class, 'index']);
    Route::post('/orders', [OrderController::class, 'store']);
    Route::post('/orders/{order}/proof', [OrderController::class, 'proof']);
    Route::patch('/orders/{order}/received', [OrderController::class, 'received']);

    // Admin
    Route::get('/admin/products', [AdminController::class, 'products']);
    Route::patch('/admin/products/{product}/publish', [ProductController::class, 'publish']);
    Route::get('/admin/payments', [AdminController::class, 'payments']);
    Route::patch('/admin/payments/{payment}/confirm', [AdminController::class, 'confirm']);
    Route::patch('/admin/payments/{payment}/reject', [AdminController::class, 'reject']);

    // Admin: kategori dan tampilan
    Route::post('/admin/categories', [CategoryController::class, 'store']);
    Route::post('/admin/categories/{category}', [CategoryController::class, 'update']);
    Route::delete('/admin/categories/{category}', [CategoryController::class, 'destroy']);
    Route::post('/admin/settings/hero', [SettingController::class, 'hero']);
    Route::delete('/admin/settings/hero', [SettingController::class, 'resetHero']);
});
