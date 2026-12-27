<?php

namespace App\Console\Commands;

use App\Actions\JoinPatungan;
use App\Enums\PatunganStatus;
use App\Enums\UserRole;
use App\Models\Patungan;
use App\Models\User;
use App\Services\WalletService;
use Illuminate\Console\Attributes\Description;
use Illuminate\Console\Attributes\Signature;
use Illuminate\Console\Command;
use Illuminate\Support\Str;

#[Signature('demo:batch {action : open, fill atau close} {name : produk untuk open (beras, telur, minyak, gula) atau id patungan untuk fill dan close} {--days=2 : open, berapa hari lagi ditutup} {--quota= : open, target kuota batch baru (bawaan: sama dengan batch seed)}')]
#[Description('Demo dan uji manual: buka batch baru, isi kuotanya, atau tutup sekarang. Hanya local dan testing')]
class DemoBatch extends Command
{
    private const DEMO_PHONE = '+6280000000000';

    public function handle(JoinPatungan $join, WalletService $wallets): int
    {
        if (! app()->environment(['local', 'testing'])) {
            $this->error('demo:batch hanya jalan di APP_ENV local atau testing.');

            return self::FAILURE;
        }

        $name = (string) $this->argument('name');

        return match ($this->argument('action')) {
            'open' => $this->open($name),
            'fill' => $this->fill($name, $join, $wallets),
            'close' => $this->close($name),
            default => $this->refuse('Aksi harus open, fill, atau close.'),
        };
    }

    /** Batch baru dari patungan seed `{produk}-1`; batch lama tidak disentuh. */
    private function open(string $product): int
    {
        $template = Patungan::find("{$product}-1");
        if ($template === null) {
            return $this->refuse("Template {$product}-1 tidak ada. Jalankan php artisan db:seed dulu.");
        }

        for ($n = 2; Patungan::whereKey("{$product}-{$n}")->exists(); $n++);

        $batch = $template->replicate();
        $batch->id = "{$product}-{$n}";
        $batch->collected_qty = 0;
        $batch->target_qty = (int) ($this->option('quota') ?: $template->target_qty);
        $batch->status = PatunganStatus::Open;
        $batch->closes_at = now()->addDays((int) $this->option('days'));
        $batch->save();

        $this->info("Batch {$batch->id} dibuka: 0 dari {$batch->target_qty} {$batch->unit}, tutup {$batch->closes_at}.");

        return self::SUCCESS;
    }

    /** Tetangga demo membeli sisa kuota lewat jalur join asli (kuota atomik, ledger, status). */
    private function fill(string $id, JoinPatungan $join, WalletService $wallets): int
    {
        $patungan = Patungan::find($id);
        if ($patungan === null || ! $patungan->isJoinable() || $patungan->remaining() === 0) {
            return $this->refuse("{$id} tidak ada, sudah ditutup, atau sudah penuh.");
        }

        $neighbour = User::updateOrCreate(
            ['phone' => self::DEMO_PHONE],
            ['name' => 'Tetangga Demo', 'role' => UserRole::Warga, 'rt_id' => $patungan->rt_id],
        );

        $qty = $patungan->remaining();
        $short = $patungan->totalFor($qty) - $wallets->balance($neighbour);
        if ($short > 0) {
            $wallets->credit($neighbour, $short, 'topup_simulated');
        }

        [, $after] = $join($neighbour, $id, $qty, 'demo-'.Str::uuid());
        $this->info("{$id}: tetangga demo membeli {$qty} {$after->unit}, status sekarang {$after->status->value}.");

        return self::SUCCESS;
    }

    /** Majukan deadline lalu jalankan penutup sungguhan: penuh jadi fulfilled, kurang jadi batal + refund. */
    private function close(string $id): int
    {
        $patungan = Patungan::find($id);
        if ($patungan === null || $patungan->status !== PatunganStatus::Open) {
            return $this->refuse("{$id} tidak ada atau sudah tidak open.");
        }

        $patungan->update(['closes_at' => now()->subMinute()]);
        $this->call('patungan:close-expired');
        $this->info("{$id}: status sekarang {$patungan->fresh()->status->value}.");

        return self::SUCCESS;
    }

    private function refuse(string $message): int
    {
        $this->error($message);

        return self::FAILURE;
    }
}
