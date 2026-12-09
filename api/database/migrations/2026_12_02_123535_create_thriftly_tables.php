<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Satu tabel users untuk pembeli dan penjual; admin dibedakan lewat kolom role
        Schema::table('users', function (Blueprint $table) {
            $table->string('role')->default('user');          // user | admin
            $table->string('city')->nullable();
            $table->unsignedBigInteger('balance')->default(0); // saldo THRIFTLY Pay
        });

        Schema::create('products', function (Blueprint $table) {
            $table->id();
            $table->foreignId('seller_id')->constrained('users')->cascadeOnDelete();
            $table->string('name');
            $table->string('brand');
            $table->string('city');
            $table->unsignedInteger('price');
            $table->unsignedInteger('old_price');
            $table->string('size');
            $table->decimal('cond', 3, 1);                     // skor kondisi 8.5 - 10
            $table->string('category');
            $table->text('description')->nullable();
            $table->string('status')->default('pending');      // pending | published | sold
            $table->timestamps();
        });

        Schema::create('product_images', function (Blueprint $table) {
            $table->id();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->string('path');
            $table->timestamps();
        });

        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->foreignId('buyer_id')->constrained('users');
            $table->foreignId('seller_id')->constrained('users');
            $table->foreignId('product_id')->constrained();
            $table->unsignedInteger('total');
            // menunggu_konfirmasi | diproses | dikirim | selesai | dibatalkan
            $table->string('status')->default('menunggu_konfirmasi');
            $table->timestamps();
        });

        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('order_id')->constrained()->cascadeOnDelete();
            $table->string('method');                          // qris | transfer
            $table->string('proof_path')->nullable();          // foto bukti bayar
            $table->string('status')->default('pending');      // pending | confirmed | rejected
            $table->foreignId('confirmed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('confirmed_at')->nullable();
            $table->timestamps();
        });

        Schema::create('wishlists', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained()->cascadeOnDelete();
            $table->foreignId('product_id')->constrained()->cascadeOnDelete();
            $table->timestamps();
            $table->unique(['user_id', 'product_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('wishlists');
        Schema::dropIfExists('payments');
        Schema::dropIfExists('orders');
        Schema::dropIfExists('product_images');
        Schema::dropIfExists('products');
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn(['role', 'city', 'balance']);
        });
    }
};