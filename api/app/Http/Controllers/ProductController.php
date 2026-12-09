<?php

namespace App\Http\Controllers;

use App\Models\Product;
use Illuminate\Http\Request;

class ProductController extends Controller
{
    // Publik: daftar produk yang sudah terbit (filter: category, q, sort)
    public function index(Request $request)
    {
        $query = Product::with('images', 'seller:id,name')->where('status', 'published');

        if ($request->filled('category')) {
            $query->where('category', $request->category);
        }

        if ($request->filled('q')) {
            $q = $request->q;
            $query->where(fn ($w) => $w->where('name', 'like', "%{$q}%")->orWhere('brand', 'like', "%{$q}%"));
        }

        if ($request->sort === 'price_asc') {
            $query->orderBy('price');
        } elseif ($request->sort === 'price_desc') {
            $query->orderByDesc('price');
        } else {
            $query->latest();
        }

        return $query->paginate(20);
    }

    // Publik: detail satu produk
    public function show(Product $product)
    {
        abort_unless($product->status === 'published', 404);

        return $product->load('images', 'seller:id,name');
    }

    // Penjual: daftar produk milik sendiri (semua status)
    public function mine(Request $request)
    {
        return $request->user()->products()->with('images')->latest()->get();
    }

    // Penjual: unggah produk baru, status awal "pending" (menunggu kurasi admin)
    public function store(Request $request)
    {
        $data = $request->validate([
            'name' => 'required|string|max:150',
            'brand' => 'required|string|max:80',
            'city' => 'required|string|max:80',
            'price' => 'required|integer|min:1000',
            'old_price' => 'nullable|integer',
            'size' => 'required|string|max:20',
            'cond' => 'required|numeric|in:8.5,9,9.5,10',
            'category' => 'required|exists:categories,name',
            'description' => 'nullable|string',
            'images' => 'nullable|array|max:5',
            'images.*' => 'image|max:4096',
        ], ['category.exists' => 'Kategori tidak ditemukan']);

        $fields = collect($data)->except('images')->all();
        $fields['old_price'] = $data['old_price'] ?? $data['price'] * 3;
        $fields['status'] = 'pending';

        $product = $request->user()->products()->create($fields);

        foreach ($request->file('images', []) as $image) {
            $product->images()->create(['path' => $image->store('products', 'public')]);
        }

        return response()->json($product->load('images'), 201);
    }

    // Admin: setujui produk setelah dikurasi
    public function publish(Request $request, Product $product)
    {
        abort_unless($request->user()->role === 'admin', 403, 'Hanya admin yang boleh mengurasi produk');

        $product->update(['status' => 'published']);

        return $product;
    }
}
