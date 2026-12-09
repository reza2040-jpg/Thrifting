<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class SettingController extends Controller
{
    private function onlyAdmin(Request $request): void
    {
        abort_unless($request->user()->role === 'admin', 403, 'Hanya admin');
    }

    private function current(): ?string
    {
        return DB::table('settings')->where('name', 'hero_image')->value('value');
    }

    private function payload(): array
    {
        $path = $this->current();

        return ['hero_image_url' => $path ? url('api/files/' . $path) : null];
    }

    // Publik: pengaturan tampilan (foto banner Beranda)
    public function show()
    {
        return $this->payload();
    }

    // Admin: ganti foto banner Beranda
    public function hero(Request $request)
    {
        $this->onlyAdmin($request);
        $request->validate(['image' => 'required|image|max:6144']);

        if ($old = $this->current()) {
            Storage::disk('public')->delete($old);
        }

        $path = $request->file('image')->store('banners', 'public');
        DB::table('settings')->updateOrInsert(['name' => 'hero_image'], ['value' => $path]);

        return $this->payload();
    }

    // Admin: kembalikan ke foto banner bawaan aplikasi
    public function resetHero(Request $request)
    {
        $this->onlyAdmin($request);

        if ($old = $this->current()) {
            Storage::disk('public')->delete($old);
        }
        DB::table('settings')->where('name', 'hero_image')->delete();

        return $this->payload();
    }
}
