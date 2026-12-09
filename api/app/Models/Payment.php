<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Payment extends Model
{
    protected $fillable = ['order_id', 'method', 'proof_path', 'status', 'confirmed_by', 'confirmed_at'];

    protected $appends = ['proof_url'];

    public function order()
    {
        return $this->belongsTo(Order::class);
    }

    public function getProofUrlAttribute(): ?string
    {
        return $this->proof_path ? url('api/files/' . $this->proof_path) : null;
    }
}