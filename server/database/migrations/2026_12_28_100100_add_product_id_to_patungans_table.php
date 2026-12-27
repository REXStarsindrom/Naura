<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Nullable: patungan seed lama tidak punya produk. Kolom name/unit/harga di patungans tetap salinan.
        Schema::table('patungans', function (Blueprint $table) {
            $table->foreignId('product_id')->nullable()->constrained('products')->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('patungans', function (Blueprint $table) {
            $table->dropConstrainedForeignId('product_id');
        });
    }
};
