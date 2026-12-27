<?php

namespace Tests\Feature;

use App\Enums\UserRole;
use App\Models\Patungan;
use App\Models\Product;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use PHPUnit\Framework\Attributes\DataProvider;
use Tests\Concerns\MakesSellers;
use Tests\Concerns\MakesUsers;
use Tests\Concerns\UsesPrivateDisk;
use Tests\TestCase;

class SellerProductsTest extends TestCase
{
    use MakesSellers, MakesUsers, RefreshDatabase, UsesPrivateDisk;

    private const SHAPE = ['active', 'group_price', 'id', 'image_url', 'name', 'normal_price', 'seller', 'unit'];

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        $this->usePrivateDisk();
    }

    private function valid(array $override = []): array
    {
        return ['name' => 'Gula Pasir', 'unit' => 'kg', 'normal_price' => 17500, 'group_price' => 15500, ...$override];
    }

    private function create(array $override = [], ?string $key = null)
    {
        return $this->postJson('/api/v1/seller/products', $this->valid($override), ['Idempotency-Key' => $key ?? Str::random(32)]);
    }

    // ---------- hak akses ----------

    /** @return array<string, array{0: string, 1: string, 2: string}> */
    public static function forbiddenCombos(): array
    {
        $endpoints = [
            ['GET', '/api/v1/seller/products'],
            ['POST', '/api/v1/seller/products'],
            ['GET', '/api/v1/seller/products/{id}'],
            ['PATCH', '/api/v1/seller/products/{id}'],
            ['DELETE', '/api/v1/seller/products/{id}'],
            ['POST', '/api/v1/seller/products/{id}/photo'],
            ['GET', '/api/v1/seller/orders'],
        ];
        $cases = [];
        foreach ([UserRole::Warga, UserRole::MitraAntar, UserRole::Admin] as $role) {
            foreach ($endpoints as [$method, $uri]) {
                $cases["{$role->value} {$method} {$uri}"] = [$role->value, $method, $uri];
            }
        }

        return $cases;
    }

    #[DataProvider('forbiddenCombos')]
    public function test_every_role_except_penjual_is_403_on_seller_endpoints(string $role, string $method, string $uri): void
    {
        $product = $this->product($this->penjual());
        Sanctum::actingAs(User::factory()->role(UserRole::from($role))->create(['rt_id' => $this->rtId()]));

        $this->json($method, str_replace('{id}', (string) $product->id, $uri), $this->valid())->assertForbidden();

        $this->assertSame(1, Product::count());
        $this->assertSame('Beras Pandan Wangi', $product->fresh()->name);
    }

    public function test_seller_endpoints_need_a_token(): void
    {
        $this->getJson('/api/v1/seller/products')->assertUnauthorized();
        $this->postJson('/api/v1/seller/products', $this->valid())->assertUnauthorized();
        $this->getJson('/api/v1/seller/orders')->assertUnauthorized();
        $this->getJson('/api/v1/products')->assertUnauthorized();
    }

    public function test_a_seller_cannot_touch_another_sellers_product(): void
    {
        $mine = $this->penjual('Toko Saya');
        $theirs = $this->product($this->penjual('Toko Lain'));
        Sanctum::actingAs($mine);
        $url = "/api/v1/seller/products/{$theirs->id}";

        $this->getJson($url)->assertForbidden();
        $this->patchJson($url, ['name' => 'Dibajak'])->assertForbidden();
        $this->deleteJson($url)->assertForbidden();
        $this->postJson("{$url}/photo", ['photo' => UploadedFile::fake()->image('a.jpg')])->assertForbidden();

        $fresh = $theirs->fresh();
        $this->assertSame('Beras Pandan Wangi', $fresh->name);
        $this->assertNull($fresh->image_path);
    }

    // ---------- buat, baca, ubah ----------

    public function test_create_returns_the_json_shape_and_owns_the_product(): void
    {
        $seller = $this->penjual('Toko Grosir Berkah');
        Sanctum::actingAs($seller);

        $response = $this->create()->assertCreated();

        $this->assertEqualsCanonicalizing(self::SHAPE, array_keys($response->json()));
        $this->assertSame('Gula Pasir', $response->json('name'));
        $this->assertSame(17500, $response->json('normal_price'));
        $this->assertSame(15500, $response->json('group_price'));
        $this->assertTrue($response->json('active'));
        $this->assertNull($response->json('image_url'));
        $this->assertSame('Toko Grosir Berkah', $response->json('seller'));
        $this->assertSame($seller->id, Product::findOrFail($response->json('id'))->user_id);
    }

    public function test_the_owner_comes_from_the_token_never_from_the_body(): void
    {
        $other = $this->penjual('Toko Lain');
        $seller = $this->penjual();
        Sanctum::actingAs($seller);

        $id = $this->create(['user_id' => $other->id, 'active' => false])
            ->assertCreated()->json('id');

        $this->assertSame($seller->id, Product::findOrFail($id)->user_id);
    }

    public function test_a_retry_with_the_same_key_returns_the_same_product(): void
    {
        Sanctum::actingAs($this->penjual());

        $first = $this->create(key: 'kunci-yang-sama')->assertCreated()->json();
        $second = $this->create(key: 'kunci-yang-sama')->assertCreated()->json();
        $this->assertSame($first, $second);
        $this->assertSame(1, Product::count());

        Sanctum::actingAs($this->penjual('Toko Lain'));
        $this->assertNotSame($first['id'], $this->create(key: 'kunci-yang-sama')->assertCreated()->json('id'));
    }

    public function test_create_needs_an_idempotency_key(): void
    {
        Sanctum::actingAs($this->penjual());

        $this->postJson('/api/v1/seller/products', $this->valid())->assertJsonValidationErrors('idempotency_key');
        $this->assertSame(0, Product::count());
    }

    public function test_list_returns_only_my_products_newest_first(): void
    {
        $seller = $this->penjual();
        $first = $this->product($seller, ['name' => 'Beras']);
        $second = $this->product($seller, ['name' => 'Telur', 'active' => false]);
        $this->product($this->penjual('Toko Lain'), ['name' => 'Bukan punya saya']);
        Sanctum::actingAs($seller);

        $rows = $this->getJson('/api/v1/seller/products')->assertOk()->json();

        $this->assertSame([$second->id, $first->id], array_column($rows, 'id'));
        $this->assertFalse($rows[0]['active']);
    }

    public function test_show_returns_my_product(): void
    {
        $seller = $this->penjual();
        $product = $this->product($seller);
        Sanctum::actingAs($seller);

        $this->getJson("/api/v1/seller/products/{$product->id}")->assertOk()->assertJsonPath('id', $product->id);
        $this->getJson('/api/v1/seller/products/99999')->assertNotFound();
    }

    public function test_patch_changes_only_the_given_fields_and_toggles_active(): void
    {
        $seller = $this->penjual();
        $product = $this->product($seller);
        Sanctum::actingAs($seller);

        $this->patchJson("/api/v1/seller/products/{$product->id}", ['active' => false])
            ->assertOk()->assertJsonPath('active', false)->assertJsonPath('name', 'Beras Pandan Wangi');
        $this->patchJson("/api/v1/seller/products/{$product->id}", ['name' => 'Beras Premium', 'group_price' => 16000])
            ->assertOk()->assertJsonPath('name', 'Beras Premium')->assertJsonPath('group_price', 16000);

        $fresh = $product->fresh();
        $this->assertFalse($fresh->active);
        $this->assertSame(20000, $fresh->normal_price);
        $this->assertSame(16000, $fresh->group_price);
    }

    public function test_patch_validates_the_prices_against_the_stored_ones(): void
    {
        $seller = $this->penjual();
        $product = $this->product($seller); // normal 20000, patungan 17000
        Sanctum::actingAs($seller);

        // Menurunkan harga normal sampai di bawah harga patungan yang tersimpan harus ditolak.
        $this->patchJson("/api/v1/seller/products/{$product->id}", ['normal_price' => 16000])
            ->assertUnprocessable()->assertJsonValidationErrors('group_price');
        $this->patchJson("/api/v1/seller/products/{$product->id}", ['group_price' => 20000])
            ->assertUnprocessable()->assertJsonValidationErrors('group_price');

        $this->assertSame(20000, $product->fresh()->normal_price);
        $this->assertSame(17000, $product->fresh()->group_price);
    }

    /** @return array<string, array{0: array<string, mixed>, 1: string}> */
    public static function invalidBodies(): array
    {
        return [
            'nama kosong' => [['name' => ''], 'name'],
            'nama 1 huruf' => [['name' => 'a'], 'name'],
            'nama 61 huruf' => [['name' => str_repeat('a', 61)], 'name'],
            'satuan kosong' => [['unit' => ''], 'unit'],
            'satuan 13 huruf' => [['unit' => str_repeat('k', 13)], 'unit'],
            'harga normal nol' => [['normal_price' => 0, 'group_price' => 0], 'normal_price'],
            'harga normal negatif' => [['normal_price' => -5], 'normal_price'],
            'harga normal teks' => [['normal_price' => 'mahal'], 'normal_price'],
            'harga normal desimal' => [['normal_price' => 100.5], 'normal_price'],
            'harga normal terlalu besar' => [['normal_price' => 1_000_001], 'normal_price'],
            'harga patungan nol' => [['group_price' => 0], 'group_price'],
            'harga patungan sama dengan normal' => [['group_price' => 17500], 'group_price'],
            'harga patungan di atas normal' => [['group_price' => 20000], 'group_price'],
            'active bukan boolean' => [['active' => 'mungkin'], 'active'],
        ];
    }

    #[DataProvider('invalidBodies')]
    public function test_create_rejects_invalid_input(array $override, string $field): void
    {
        Sanctum::actingAs($this->penjual());

        $this->create($override)
            ->assertUnprocessable()->assertJsonValidationErrors($field);

        $this->assertSame(0, Product::count());
    }

    public function test_create_needs_every_field(): void
    {
        Sanctum::actingAs($this->penjual());

        $this->postJson('/api/v1/seller/products', [])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['name', 'unit', 'normal_price', 'group_price']);
    }

    // ---------- hapus ----------

    public function test_delete_removes_an_unused_product_and_its_photo(): void
    {
        $seller = $this->penjual();
        Sanctum::actingAs($seller);
        $id = $this->create()->json('id');
        $this->postJson("/api/v1/seller/products/{$id}/photo", ['photo' => UploadedFile::fake()->image('a.jpg')])->assertOk();
        $path = Product::findOrFail($id)->image_path;

        $this->deleteJson("/api/v1/seller/products/{$id}")->assertNoContent();

        $this->assertNull(Product::find($id));
        $this->assertFalse(Storage::disk('private')->exists($path));
    }

    public function test_a_product_used_by_a_patungan_cannot_be_deleted_only_deactivated(): void
    {
        $seller = $this->penjual();
        $product = $this->product($seller);
        Patungan::whereKey('beras-1')->update(['product_id' => $product->id]);
        Sanctum::actingAs($seller);

        $this->deleteJson("/api/v1/seller/products/{$product->id}")->assertStatus(409);

        $this->assertNotNull($product->fresh());
        $this->assertSame($product->id, Patungan::find('beras-1')->product_id);
        $this->patchJson("/api/v1/seller/products/{$product->id}", ['active' => false])->assertOk();
    }

    // ---------- foto ----------

    public function test_photo_upload_stores_privately_and_returns_a_signed_url(): void
    {
        $seller = $this->penjual();
        $product = $this->product($seller);
        Sanctum::actingAs($seller);

        $response = $this->postJson("/api/v1/seller/products/{$product->id}/photo", [
            'photo' => UploadedFile::fake()->image('beras.jpg', 80, 80),
        ])->assertOk();

        $path = $product->fresh()->image_path;
        $this->assertStringStartsWith('products/', $path);
        $this->assertTrue(Storage::disk('private')->exists($path));

        $url = $response->json('image_url');
        $this->assertStringContainsString('signature=', $url);
        $this->get($url)->assertOk();
        $this->get(strtok($url, '?'))->assertForbidden(); // tanpa tanda tangan
        $this->assertFileDoesNotExist(public_path($path));
    }

    public function test_replacing_the_photo_deletes_the_old_file(): void
    {
        $seller = $this->penjual();
        $product = $this->product($seller);
        Sanctum::actingAs($seller);
        $url = "/api/v1/seller/products/{$product->id}/photo";

        $this->postJson($url, ['photo' => UploadedFile::fake()->image('a.jpg')])->assertOk();
        $old = $product->fresh()->image_path;
        $this->postJson($url, ['photo' => UploadedFile::fake()->image('b.png')])->assertOk();
        $new = $product->fresh()->image_path;

        $this->assertNotSame($old, $new);
        $this->assertFalse(Storage::disk('private')->exists($old));
        $this->assertTrue(Storage::disk('private')->exists($new));
    }

    /** Berkas sungguhan di disk: UploadedFile::fake() menebak tipe dari nama, bukan isi, jadi tidak menguji pemeriksaan isi. */
    private static function realFile(string $name, string $content): UploadedFile
    {
        $path = tempnam(sys_get_temp_dir(), 'naura');
        file_put_contents($path, $content);

        return new UploadedFile($path, $name, null, null, true);
    }

    /** @return array<string, array{0: callable}> */
    public static function badPhotos(): array
    {
        return [
            'tanpa berkas' => [fn () => null],
            'bukan berkas' => [fn () => 'teks'],
            'dokumen teks' => [fn () => self::realFile('catatan.txt', 'halo')],
            'php menyamar jpg' => [fn () => self::realFile('x.jpg', '<?php echo 1;')],
            'html menyamar png' => [fn () => self::realFile('x.png', '<html><script>alert(1)</script></html>')],
            'svg' => [fn () => self::realFile('x.svg', '<svg xmlns="http://www.w3.org/2000/svg"><script>1</script></svg>')],
            'terlalu besar' => [fn () => UploadedFile::fake()->image('besar.jpg')->size(5000)],
        ];
    }

    #[DataProvider('badPhotos')]
    public function test_photo_upload_rejects_non_images_and_big_files(callable $make): void
    {
        $seller = $this->penjual();
        $product = $this->product($seller);
        Sanctum::actingAs($seller);

        $this->postJson("/api/v1/seller/products/{$product->id}/photo", ['photo' => $make()])
            ->assertUnprocessable()->assertJsonValidationErrors('photo');

        $this->assertNull($product->fresh()->image_path);
        $this->assertSame([], Storage::disk('private')->allFiles());
    }

    // ---------- katalog untuk warga ----------

    public function test_warga_catalog_lists_active_products_of_every_seller(): void
    {
        $a = $this->penjual('Toko A');
        $b = $this->penjual('Toko B');
        $beras = $this->product($a, ['name' => 'Beras']);
        $minyak = $this->product($b, ['name' => 'Minyak']);
        $this->product($b, ['name' => 'Tersembunyi', 'active' => false]);
        Sanctum::actingAs($this->warga());

        $rows = $this->getJson('/api/v1/products')->assertOk()->json();

        $this->assertEqualsCanonicalizing([$beras->id, $minyak->id], array_column($rows, 'id'));
        $this->assertEqualsCanonicalizing(self::SHAPE, array_keys($rows[0]));
        $this->assertEqualsCanonicalizing(['Toko A', 'Toko B'], array_column($rows, 'seller'));
    }

    public function test_catalog_is_empty_when_nobody_sells_anything(): void
    {
        Sanctum::actingAs($this->warga());

        $this->getJson('/api/v1/products')->assertOk()->assertExactJson([]);
    }

    public function test_catalog_photo_urls_are_signed(): void
    {
        $product = $this->product($this->penjual(), ['image_path' => 'products/abc.jpg']);
        Sanctum::actingAs($this->warga());

        $url = $this->getJson('/api/v1/products')->assertOk()->json('0.image_url');

        $this->assertStringContainsString('signature=', $url);
        $this->assertNotNull($product);
    }
}
