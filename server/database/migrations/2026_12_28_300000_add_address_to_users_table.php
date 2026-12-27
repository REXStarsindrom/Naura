<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /** Alamat rumah dari pin peta. Semua nullable: akun lama belum punya alamat. */
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->string('address_text')->nullable();
            $table->decimal('address_lat', 10, 7)->nullable();
            $table->decimal('address_lng', 10, 7)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropColumn(['address_text', 'address_lat', 'address_lng']);
        });
    }
};
