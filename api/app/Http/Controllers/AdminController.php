<?php

namespace App\Http\Controllers;

use App\Models\Payment;
use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AdminController extends Controller
{
    private function onlyAdmin(Request $request): void
    {
        abort_unless($request->user()->role === 'admin', 403, 'Hanya admin');
    }

    // Produk yang menunggu kurasi
    public function products(Request $request)
    {
        $this->onlyAdmin($request);

        return Product::with('images', 'seller:id,name')
            ->where('status', 'pending')
            ->latest()
            ->get();
    }

    // Pembayaran yang perlu dicek (default: pending)
    public function payments(Request $request)
    {
        $this->onlyAdmin($request);

        return Payment::with('order.product', 'order.buyer:id,name')
            ->where('status', $request->get('status', 'pending'))
            ->latest()
            ->get();
    }

    // Admin sudah melihat uang masuk: pesanan diproses, barang jadi terjual
    public function confirm(Request $request, Payment $payment)
    {
        $this->onlyAdmin($request);
        abort_unless($payment->status === 'pending', 422, 'Pembayaran sudah diproses');

        DB::transaction(function () use ($request, $payment) {
            $payment->update([
                'status' => 'confirmed',
                'confirmed_by' => $request->user()->id,
                'confirmed_at' => now(),
            ]);
            $payment->order->update(['status' => 'diproses']);
            $payment->order->product->update(['status' => 'sold']);
        });

        return $payment->fresh('order');
    }

    // Pembayaran tidak valid: pesanan batal, barang tayang lagi
    public function reject(Request $request, Payment $payment)
    {
        $this->onlyAdmin($request);
        abort_unless($payment->status === 'pending', 422, 'Pembayaran sudah diproses');

        DB::transaction(function () use ($request, $payment) {
            $payment->update([
                'status' => 'rejected',
                'confirmed_by' => $request->user()->id,
                'confirmed_at' => now(),
            ]);
            $payment->order->update(['status' => 'dibatalkan']);
            $payment->order->product->update(['status' => 'published']);
        });

        return $payment->fresh('order');
    }
}