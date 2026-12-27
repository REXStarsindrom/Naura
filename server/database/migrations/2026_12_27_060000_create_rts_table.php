<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('rts', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('kelurahan');
            $table->string('posko_name');
            $table->decimal('posko_lat', 10, 7);
            $table->decimal('posko_lng', 10, 7);
            $table->timestamps();
        });

        Schema::table('users', function (Blueprint $table) {
            $table->foreignId('rt_id')->nullable()->after('role')->constrained('rts')->nullOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table) {
            $table->dropConstrainedForeignId('rt_id');
        });
        Schema::dropIfExists('rts');
    }
};
