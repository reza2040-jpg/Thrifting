<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\Product;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class CategoryController extends Controller
{
    private function onlyAdmin(Request $request): void
    {
        abort_unless($request->user()->role === 'admin', 403, 'Hanya admin');
    }

    private function deleteFile(?string $path): void
    {
        if ($path) {
            Storage::disk('public')->delete($path);
        }
    }

    // Publik: daftar kategori (untuk Beranda, filter Katalog, dan form Jual Barang)
    public function index()
    {
        return Category::orderBy('sort_order')->orderBy('id')->get();
    }

    // Admin: tambah kategori
    public function store(Request $request)
    {
        $this->onlyAdmin($request);

        $data = $request->validate([
            'name' => 'required|string|max:40|unique:categories,name',
            'image' => 'nullable|image|max:4096',
        ], ['name.unique' => 'Nama kategori sudah ada']);

        $category = Category::create([
            'name' => trim($data['name']),
            'sort_order' => (Category::max('sort_order') ?? 0) + 1,
            'image_path' => $request->hasFile('image') ? $request->file('image')->store('categories', 'public') : null,
        ]);

        return response()->json($category, 201);
    }

    // Admin: ubah nama dan/atau foto (dikirim dengan POST karena memakai unggah file)
    public function update(Request $request, Category $category)
    {
        $this->onlyAdmin($request);

        $data = $request->validate([
            'name' => 'required|string|max:40|unique:categories,name,' . $category->id,
            'image' => 'nullable|image|max:4096',
        ], ['name.unique' => 'Nama kategori sudah ada']);

        DB::transaction(function () use ($request, $category, $data) {
            $name = trim($data['name']);

            if ($category->name !== $name) {
                // produk yang memakai nama lama ikut berpindah ke nama baru
                Product::where('category', $category->name)->update(['category' => $name]);
                $category->name = $name;
            }

            if ($request->hasFile('image')) {
                $this->deleteFile($category->image_path);
                $category->image_path = $request->file('image')->store('categories', 'public');
            }

            $category->save();
        });

        return $category->fresh();
    }

    // Admin: hapus kategori (hanya kalau tidak ada produk yang memakainya)
    public function destroy(Request $request, Category $category)
    {
        $this->onlyAdmin($request);

        abort_if(
            Product::where('category', $category->name)->exists(),
            422,
            'Kategori masih dipakai oleh produk, jadi tidak bisa dihapus'
        );

        $this->deleteFile($category->image_path);
        $category->delete();

        return response()->json(['message' => 'Kategori dihapus']);
    }
}
