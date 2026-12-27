<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Baris lama otomatis wallet: semuanya dulu dibayar dari dompet.
        Schema::table('participations', function (Blueprint $table) {
            $table->string('payment_method')->default('wallet')->after('amount');
            $table->index(['user_id', 'payment_method', 'status']);
        });
    }

    public function down(): void
    {
        Schema::table('participations', function (Blueprint $table) {
            $table->dropIndex(['user_id', 'payment_method', 'status']);
            $table->dropColumn('payment_method');
        });
    }
};
