<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Nullable: baris seed dan baris lama tidak punya kunci (NULL tidak saling bentrok di indeks unik).
        Schema::table('patungans', function (Blueprint $table) {
            $table->string('idempotency_key', 64)->nullable();
            $table->unique(['opener_id', 'idempotency_key']);
        });
        Schema::table('products', function (Blueprint $table) {
            $table->string('idempotency_key', 64)->nullable();
            $table->unique(['user_id', 'idempotency_key']);
        });
    }

    public function down(): void
    {
        Schema::table('patungans', function (Blueprint $table) {
            $table->dropUnique(['opener_id', 'idempotency_key']);
            $table->dropColumn('idempotency_key');
        });
        Schema::table('products', function (Blueprint $table) {
            $table->dropUnique(['user_id', 'idempotency_key']);
            $table->dropColumn('idempotency_key');
        });
    }
};
