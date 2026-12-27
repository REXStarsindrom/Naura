<?php

namespace Tests\Concerns;

use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Storage;

/**
 * Arahkan disk `private` ke folder sementara. Jangan pakai Storage::fake('private'): fake
 * mengganti pembuat URL bertanda tangan, padahal itu yang harus diuji.
 * Panggil usePrivateDisk() di setUp().
 */
trait UsesPrivateDisk
{
    /** Root asli dari config, sebelum diarahkan ke folder sementara. */
    protected string $realPrivateRoot;

    protected function usePrivateDisk(): void
    {
        $this->realPrivateRoot = config('filesystems.disks.private.root');
        $root = sys_get_temp_dir().'/naura-private-'.bin2hex(random_bytes(6));

        config(['filesystems.disks.private.root' => $root]);
        Storage::forgetDisk('private');

        $this->beforeApplicationDestroyed(fn () => File::deleteDirectory($root));
    }
}
