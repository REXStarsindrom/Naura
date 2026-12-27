<?php

namespace App\Http\Requests;

use App\Enums\UserRole;
use App\Models\Product;
use Illuminate\Auth\Access\Response;
use Illuminate\Contracts\Validation\Validator;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Support\Carbon;
use Illuminate\Validation\Rule;

/** POST /patungan: warga yang sudah punya RT membuka patungan dari barang penjual. */
class OpenPatunganRequest extends FormRequest
{
    public const TARGET_MIN = 2;

    public const TARGET_MAX = 500;

    public const CLOSES_MIN_HOURS = 1;

    public const CLOSES_MAX_DAYS = 14;

    public function authorize(): Response
    {
        $user = $this->user();

        return match (true) {
            $user->role !== UserRole::Warga => Response::deny('Hanya warga yang bisa membuka patungan.'),
            $user->rt_id === null => Response::deny('Pilih RT di Profil dulu sebelum membuka patungan.'),
            default => Response::allow(),
        };
    }

    public function rules(): array
    {
        return [
            'product_id' => ['required', 'integer', Rule::exists('products', 'id')->where('active', true)],
            'target_qty' => ['required', 'integer', 'min:'.self::TARGET_MIN, 'max:'.self::TARGET_MAX],
            'group_price' => ['required', 'integer', 'min:1', 'max:'.Product::MAX_PRICE],
            'closes_at' => ['required', 'date'],
            'pickup_place' => ['nullable', 'string', 'max:80'],
            'pickup_time' => ['nullable', 'string', 'max:60'],
        ];
    }

    /** Tampil apa adanya di app: terjadi bila penjual menonaktifkan barang selagi formulir terbuka. */
    public function messages(): array
    {
        return ['product_id.exists' => 'Barang ini sudah tidak tersedia. Pilih barang lain.'];
    }

    /** Aturan yang bergantung pada waktu sekarang dan harga barang. Memakai now() supaya bisa diuji dengan waktu palsu. */
    public function after(): array
    {
        return [function (Validator $validator): void {
            $errors = $validator->errors();

            if (! $errors->has('product_id') && ! $errors->has('group_price')) {
                $normal = Product::whereKey($this->integer('product_id'))->value('normal_price');
                if ($this->integer('group_price') >= $normal) {
                    $errors->add('group_price', 'Harga patungan harus lebih kecil dari harga normal barang.');
                }
            }

            if (! $errors->has('closes_at')) {
                $closes = $this->closesAt();
                if ($closes->lt(now()->addHours(self::CLOSES_MIN_HOURS))) {
                    $errors->add('closes_at', 'Penutupan paling cepat '.self::CLOSES_MIN_HOURS.' jam dari sekarang.');
                } elseif ($closes->gt(now()->addDays(self::CLOSES_MAX_DAYS))) {
                    $errors->add('closes_at', 'Penutupan paling lambat '.self::CLOSES_MAX_DAYS.' hari dari sekarang.');
                }
            }
        }];
    }

    /** Waktu tutup dalam zona waktu aplikasi: Eloquent menyimpan jam dinding tanpa konversi, jadi offset klien harus diseragamkan. */
    public function closesAt(): Carbon
    {
        return Carbon::parse($this->input('closes_at'))->setTimezone(config('app.timezone'));
    }
}
