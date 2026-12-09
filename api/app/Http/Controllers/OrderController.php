<?php

namespace App\Http\Controllers;

use App\Models\Order;
use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class OrderController extends Controller
{
    private const FEE = 8000; // ongkir flat + layanan - promo (sama dengan di aplikasi)

    // Pembeli: checkout satu barang
    public function store(Request $request)
    {
        $data = $request->validate([
            'product_id' => 'required|exists:products,id',
            'method' => 'required|in:qris,transfer',
        ]);

        $order = DB::transaction(function () use ($request, $data) {
            // kunci baris produk supaya tidak dibeli dua orang sekaligus (barang 1 of 1)
            $product = Product::lockForUpdate()->findOrFail($data['product_id']);

            abort_unless($product->status === 'published', 422, 'Barang ini sudah tidak tersedia');
            abort_if($product->seller_id === $request->user()->id, 422, 'Tidak bisa membeli barang sendiri');

            $product->update(['status' => 'reserved']);

            $order = Order::create([
                'buyer_id' => $request->user()->id,
                'seller_id' => $product->seller_id,
                'product_id' => $product->id,
                'total' => $product->price + self::FEE,
                'status' => 'menunggu_konfirmasi',
            ]);

            $order->payment()->create(['method' => $data['method']]);

            return $order;
        });

        return response()->json($order->load('product.images', 'payment'), 201);
    }

    // Pembeli: daftar pesanan saya
    public function index(Request $request)
    {
        return Order::with('product.images', 'payment', 'seller:id,name')
            ->where('buyer_id', $request->user()->id)
            ->latest()
            ->get();
    }

    // Penjual: daftar pesanan masuk
    public function sales(Request $request)
    {
        return Order::with('product.images', 'payment', 'buyer:id,name')
            ->where('seller_id', $request->user()->id)
            ->latest()
            ->get();
    }

    // Pembeli: unggah foto bukti bayar
    public function proof(Request $request, Order $order)
    {
        abort_unless($order->buyer_id === $request->user()->id, 403);
        $request->validate(['proof' => 'required|image|max:4096']);

        $payment = $order->payment;
        abort_unless($payment->status === 'pending', 422, 'Pembayaran sudah diproses');

        $payment->update(['proof_path' => $request->file('proof')->store('proofs', 'public')]);

        return $order->load('payment');
    }

    // Penjual: tandai pesanan sudah dikirim
    public function ship(Request $request, Order $order)
    {
        abort_unless($order->seller_id === $request->user()->id, 403);
        abort_unless($order->status === 'diproses', 422, 'Pesanan belum bisa dikirim');

        $order->update(['status' => 'dikirim']);

        return $order;
    }

    // Pembeli: konfirmasi barang diterima, saldo penjual bertambah
    public function received(Request $request, Order $order)
    {
        abort_unless($order->buyer_id === $request->user()->id, 403);
        abort_unless($order->status === 'dikirim', 422, 'Pesanan belum dikirim');

        DB::transaction(function () use ($order) {
            $order->update(['status' => 'selesai']);
            $order->seller->increment('balance', $order->product->price);
        });

        return $order;
    }
}