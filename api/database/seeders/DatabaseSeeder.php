<?php

namespace Database\Seeders;

use App\Models\Product;
use App\Models\User;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $admin = new User(['name' => 'Admin THRIFTLY', 'email' => 'admin@thriftly.test', 'password' => 'password', 'city' => 'Magelang']);
        $admin->role = 'admin';
        $admin->save();

        $seller = User::create(['name' => 'Dimas Anggara', 'email' => 'dimas@thriftly.test', 'password' => 'password', 'city' => 'Bandung']);

        $products = [
            ['Jaket Denim Vintage 70500 Oversize', 'Levi’s Vintage', 'Bandung', 185000, 650000, 'L', 9.5, 'Jaket'],
            ['Kemeja Flanel Tartan Mustard', 'Uniqlo Flannel', 'Jakarta Barat', 75000, 299000, 'M', 9, 'Kemeja'],
            ['Kaos Nirvana In Utero Faded', 'Archival Tee 1993', 'Yogyakarta', 220000, 850000, 'XL', 8.5, 'Kaos'],
            ['Celana Corduroy Cargo Earth', 'Dickies Authentic', 'Surabaya', 115000, 450000, 'L', 9, 'Celana'],
            ['Carhartt Detroit Jacket Canvas', 'Carhartt WIP', 'Bandung', 340000, 1450000, 'XL', 9, 'Jaket'],
            ['Crewneck Waffle Knit Pullover', 'Zara Knitwear', 'Jakarta Selatan', 95000, 399000, 'M', 10, 'Hoodie'],
            ['Retro Colorblock Nylon Track', 'Vintage Import', 'Malang', 125000, 480000, 'L', 9.5, 'Jaket'],
            ['Washed Olive Chino Baseball Cap', 'Polo Ralph Vintage', 'Semarang', 65000, 250000, 'All Size', 9, 'Lainnya'],
            ['Heather Grey Archival College Hoodie', 'Champion Reverse Weave', 'Denpasar', 160000, 580000, 'XL', 8.5, 'Hoodie'],
        ];

        foreach ($products as [$name, $brand, $city, $price, $old, $size, $cond, $cat]) {
            Product::create([
                'seller_id' => $seller->id,
                'name' => $name, 'brand' => $brand, 'city' => $city,
                'price' => $price, 'old_price' => $old, 'size' => $size,
                'cond' => $cond, 'category' => $cat, 'status' => 'published',
            ]);
        }
    }
}