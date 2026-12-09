<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Product extends Model
{
    protected $fillable = [
        'seller_id', 'name', 'brand', 'city', 'price', 'old_price',
        'size', 'cond', 'category', 'description', 'status',
    ];

    protected $appends = ['image_urls'];

    public function seller()
    {
        return $this->belongsTo(User::class, 'seller_id');
    }

    public function images()
    {
        return $this->hasMany(ProductImage::class);
    }

    public function getImageUrlsAttribute(): array
    {
        return $this->images->map(fn ($i) => url('api/files/' . $i->path))->all();
    }
}