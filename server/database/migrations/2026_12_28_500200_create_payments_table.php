<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('payments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('user_id')->constrained();
            $table->string('provider');
            // Referensi milik NAURA, dikirim ke penyedia dan dikembalikan di webhook.
            $table->string('reference')->unique();
            $table->string('provider_ref')->nullable()->index();
            $table->string('kind')->default('topup');
            $table->string('channel');
            $table->unsignedInteger('amount');
            // pending -> paid | failed | expired. paid tidak pernah berubah lagi.
            $table->string('status')->default('pending');
            $table->json('instructions')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->timestamp('paid_at')->nullable();
            $table->timestamps();

            $table->index(['user_id', 'status']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('payments');
    }
};
