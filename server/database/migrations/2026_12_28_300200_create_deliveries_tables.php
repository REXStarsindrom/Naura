<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('deliveries', function (Blueprint $table) {
            $table->id();
            // Satu delivery per patungan: unik, supaya persetujuan yang berulang tidak menggandakan.
            $table->string('patungan_id')->unique();
            $table->foreign('patungan_id')->references('id')->on('patungans');
            $table->foreignId('driver_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('status')->default('pending')->index();
            $table->string('fulfillment');
            $table->unsignedInteger('fee')->default(0);
            $table->timestamp('assigned_at')->nullable();
            $table->timestamp('picked_up_at')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->timestamps();

            $table->index(['driver_id', 'status']);
        });

        Schema::create('delivery_stops', function (Blueprint $table) {
            $table->id();
            $table->foreignId('delivery_id')->constrained()->cascadeOnDelete();
            $table->unsignedInteger('seq');
            // Pemilik titik. Null = titik posko tanpa pembuka patungan (semua peserta berhak).
            $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
            $table->decimal('lat', 10, 7);
            $table->decimal('lng', 10, 7);
            $table->string('address')->nullable();
            $table->string('status')->default('pending');
            $table->string('handover_code', 4);
            $table->unsignedTinyInteger('code_attempts')->default(0);
            $table->unsignedInteger('cod_amount')->default(0);
            $table->timestamp('cod_collected_at')->nullable();
            $table->timestamp('arrived_at')->nullable();
            $table->timestamp('delivered_at')->nullable();
            $table->string('handover_method')->nullable();
            $table->string('proof_photo')->nullable();
            $table->decimal('proof_lat', 10, 7)->nullable();
            $table->decimal('proof_lng', 10, 7)->nullable();
            $table->timestamps();

            $table->unique(['delivery_id', 'seq']);
        });

        // Driver yang menolak tidak melihat job itu lagi di papannya.
        Schema::create('delivery_rejections', function (Blueprint $table) {
            $table->id();
            $table->foreignId('delivery_id')->constrained()->cascadeOnDelete();
            $table->foreignId('driver_id')->constrained('users')->cascadeOnDelete();
            $table->timestamp('created_at')->useCurrent();

            $table->unique(['delivery_id', 'driver_id']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('delivery_rejections');
        Schema::dropIfExists('delivery_stops');
        Schema::dropIfExists('deliveries');
    }
};
