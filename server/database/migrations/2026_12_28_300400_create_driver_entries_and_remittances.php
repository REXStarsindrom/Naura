<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('remittances', function (Blueprint $table) {
            $table->id();
            $table->foreignId('driver_id')->constrained('users');
            $table->unsignedInteger('amount');
            $table->string('status')->default('pending')->index();
            $table->foreignId('confirmed_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamp('confirmed_at')->nullable();
            $table->timestamps();
        });

        // Ledger driver: baris tidak pernah di-UPDATE atau DELETE.
        //   job_fee      (+) upah satu job selesai
        //   cod_collected(+) tunai yang diterima dari warga (menambah tunai terutang)
        //   remittance   (-) setoran terkonfirmasi (mengurangi tunai terutang)
        Schema::create('driver_entries', function (Blueprint $table) {
            $table->id();
            $table->foreignId('driver_id')->constrained('users');
            $table->string('kind');
            $table->integer('amount');
            $table->string('ref_type');
            $table->string('ref_id');
            $table->timestamp('created_at')->useCurrent();

            // Satu kejadian = satu baris, jadi mengulang aksi tidak menggandakan uang.
            $table->unique(['kind', 'ref_type', 'ref_id']);
            $table->index(['driver_id', 'kind']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('driver_entries');
        Schema::dropIfExists('remittances');
    }
};
