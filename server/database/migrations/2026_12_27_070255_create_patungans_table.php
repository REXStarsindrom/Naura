<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('patungans', function (Blueprint $table) {
            $table->string('id')->primary();
            $table->foreignId('rt_id')->constrained('rts');
            $table->foreignId('opener_id')->nullable()->constrained('users')->nullOnDelete();
            $table->string('name');
            $table->string('seller');
            $table->string('unit');
            $table->unsignedInteger('normal_price');
            $table->unsignedInteger('group_price');
            $table->unsignedInteger('collected_qty')->default(0);
            $table->unsignedInteger('target_qty');
            $table->string('status')->default('open')->index();
            $table->timestamp('closes_at');
            $table->string('pickup_place');
            $table->string('pickup_time');
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('patungans');
    }
};
