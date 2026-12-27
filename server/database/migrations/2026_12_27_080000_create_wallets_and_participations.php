<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('wallets', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->unique()->constrained()->cascadeOnDelete();
            $table->timestamps();
        });

        // Ledger: baris tidak pernah di-UPDATE atau DELETE. Saldo = jumlah amount.
        Schema::create('wallet_entries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('wallet_id')->constrained()->cascadeOnDelete();
            $table->integer('amount');
            $table->string('kind');
            $table->string('ref_type')->nullable();
            $table->string('ref_id')->nullable();
            $table->timestamp('created_at')->useCurrent();
        });

        Schema::create('participations', function (Blueprint $table) {
            $table->id();
            $table->string('patungan_id');
            $table->foreign('patungan_id')->references('id')->on('patungans');
            $table->foreignId('user_id')->constrained();
            $table->unsignedInteger('qty');
            $table->unsignedInteger('amount');
            $table->string('status')->default('held');
            $table->string('idempotency_key');
            $table->timestamps();

            $table->unique(['user_id', 'idempotency_key']);
            $table->index('patungan_id');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('participations');
        Schema::dropIfExists('wallet_entries');
        Schema::dropIfExists('wallets');
    }
};
