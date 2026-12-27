<?php

namespace Tests\Feature;

use App\Services\PrivateFileStore;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use InvalidArgumentException;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Concerns\UsesPrivateDisk;
use Tests\TestCase;

class PrivateFileStoreTest extends TestCase
{
    use UsesPrivateDisk;

    private PrivateFileStore $files;

    protected function setUp(): void
    {
        parent::setUp();
        $this->usePrivateDisk();
        $this->files = app(PrivateFileStore::class);
    }

    private function storeImage(string $name = 'ktp-asli.jpg'): string
    {
        return $this->files->store(UploadedFile::fake()->image($name, 40, 40), 'ktp');
    }

    public function test_the_private_disk_lives_outside_every_web_folder(): void
    {
        $this->assertSame('local', config('filesystems.disks.private.driver'));
        $this->assertSame('private', config('filesystems.disks.private.visibility'));
        $this->assertStringStartsNotWith(public_path(), $this->realPrivateRoot);
        $this->assertStringStartsNotWith(storage_path('app/public'), $this->realPrivateRoot);
        $this->assertStringStartsWith(storage_path('app/private'), $this->realPrivateRoot);
    }

    public function test_store_writes_under_the_dir_with_a_server_chosen_name(): void
    {
        $path = $this->storeImage('ktp-asli.jpg');

        $this->assertMatchesRegularExpression('#^ktp/[A-Za-z0-9]{40}\.jpg$#', $path);
        $this->assertTrue(Storage::disk('private')->exists($path));
        $this->assertNotSame($path, $this->storeImage('ktp-asli.jpg'));
    }

    public function test_the_extension_comes_from_the_content_not_from_the_client_name(): void
    {
        $png = UploadedFile::fake()->image('sneaky.php', 20, 20)->mimeType('image/png');

        $path = $this->files->store($png, 'ktp');

        $this->assertStringEndsNotWith('.php', $path);
    }

    #[DataProvider('badDirs')]
    public function test_store_refuses_unsafe_dirs(string $dir): void
    {
        $this->expectException(InvalidArgumentException::class);

        $this->files->store(UploadedFile::fake()->image('a.jpg'), $dir);
    }

    public static function badDirs(): array
    {
        return [
            'kosong' => [''],
            'naik folder' => ['..'],
            'naik di tengah' => ['a/../b'],
            'mutlak' => ['/etc'],
            'spasi' => ['a b'],
            'garis ganda' => ['a//b'],
            'akhiran garis' => ['a/'],
        ];
    }

    public function test_a_signed_url_serves_the_exact_bytes(): void
    {
        $path = $this->storeImage();

        $response = $this->get($this->files->signedUrl($path))->assertOk();

        $this->assertSame(Storage::disk('private')->get($path), $response->streamedContent());
        $this->assertStringStartsWith('image/jpeg', $response->headers->get('Content-Type'));
    }

    public function test_the_signed_url_does_not_depend_on_the_host(): void
    {
        $path = $this->storeImage();
        $url = $this->files->signedUrl($path);

        $otherHost = preg_replace('#^http://[^/]+#', 'http://192.168.1.20:8000', $url);

        $this->get($otherHost)->assertOk();
    }

    public function test_no_signature_is_403(): void
    {
        $path = $this->storeImage();
        $bare = parse_url($this->files->signedUrl($path), PHP_URL_PATH);

        $this->get($bare)->assertForbidden();
    }

    public function test_a_tampered_signature_is_403(): void
    {
        $url = $this->files->signedUrl($this->storeImage());

        $this->get(substr($url, 0, -1).(str_ends_with($url, 'a') ? 'b' : 'a'))->assertForbidden();
    }

    public function test_a_signature_does_not_open_another_file(): void
    {
        $a = $this->storeImage();
        $b = $this->storeImage();
        $query = parse_url($this->files->signedUrl($a), PHP_URL_QUERY);

        $this->get("/private-files/{$b}?{$query}")->assertForbidden();
    }

    public function test_an_expired_url_is_403_and_a_fresh_one_is_fine(): void
    {
        $path = $this->storeImage();
        $url = $this->files->signedUrl($path);

        $this->travel(9)->minutes();
        $this->get($url)->assertOk();

        $this->travel(2)->minutes();
        $this->get($url)->assertForbidden();
    }

    public function test_the_lifetime_follows_the_minutes_argument(): void
    {
        $path = $this->storeImage();
        $url = $this->files->signedUrl($path, 1);

        $this->travel(2)->minutes();

        $this->get($url)->assertForbidden();
    }

    public function test_a_valid_signature_for_a_missing_file_is_404(): void
    {
        $url = $this->files->signedUrl('ktp/tidak-ada.jpg');

        $this->get($url)->assertNotFound();
    }

    public function test_uploading_through_the_served_route_is_refused_without_a_signature(): void
    {
        $this->put('/private-files/ktp/dipaksa.txt?upload=true', [])->assertForbidden();

        $this->assertFalse(Storage::disk('private')->exists('ktp/dipaksa.txt'));
    }

    public function test_the_file_is_not_reachable_through_the_public_folders(): void
    {
        $path = $this->storeImage();

        // /storage melayani disk `local` (bertanda tangan); disk `private` tidak pernah lewat sana.
        $this->assertContains($this->get("/storage/{$path}")->status(), [403, 404]);
        $this->assertFileDoesNotExist(public_path($path));
    }

    public function test_delete_removes_the_file_and_ignores_a_missing_one(): void
    {
        $path = $this->storeImage();

        $this->files->delete($path);
        $this->files->delete($path);

        $this->assertFalse(Storage::disk('private')->exists($path));
    }
}
