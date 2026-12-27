<?php

namespace Tests\Feature;

use App\Actions\CreateDelivery;
use App\Enums\Fulfillment;
use App\Enums\PaymentMethod;
use App\Exceptions\DeliveryError;
use App\Models\Delivery;
use App\Models\DeliveryStop;
use App\Models\Participation;
use App\Models\Rt;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\Concerns\MakesDeliveries;
use Tests\Concerns\MakesUsers;
use Tests\TestCase;

class CreateDeliveryTest extends TestCase
{
    use MakesDeliveries, MakesUsers, RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seedData();
        config(['delivery.fee_base' => 8000, 'delivery.fee_per_stop' => 2000]);
    }

    public function test_posko_mode_makes_one_stop_at_the_rt_posko(): void
    {
        [$delivery, $opener] = $this->poskoDelivery();
        $rt = Rt::findOrFail($this->rtId());

        $this->assertSame(Fulfillment::Posko, $delivery->fulfillment);
        $this->assertSame('pending', $delivery->status->value);
        $this->assertNull($delivery->driver_id);
        $this->assertSame(10000, $delivery->fee);

        $stop = $delivery->stops()->sole();
        $this->assertSame(1, $stop->seq);
        $this->assertEqualsWithDelta($rt->posko_lat, $stop->lat, 0.00001);
        $this->assertEqualsWithDelta($rt->posko_lng, $stop->lng, 0.00001);
        $this->assertSame('Posko RT 05', $stop->address);
        $this->assertSame($opener->id, $stop->user_id);
        $this->assertMatchesRegularExpression('/^\d{4}$/', $stop->handover_code);
        $this->assertSame('pending', $stop->status->value);
    }

    public function test_house_mode_makes_one_stop_per_resident_with_an_address(): void
    {
        [$delivery, $users] = $this->houseDelivery(3);

        $this->assertSame(Fulfillment::Rumah, $delivery->fulfillment);
        $this->assertSame(14000, $delivery->fee, 'dasar + 3 titik');

        $stops = $delivery->stops;
        $this->assertCount(3, $stops);
        $this->assertSame([1, 2, 3], $stops->pluck('seq')->all());
        $this->assertSame(collect($users)->pluck('id')->all(), $stops->pluck('user_id')->all());
        $this->assertSame('Rumah 2', $stops[1]->address);
        $this->assertEqualsWithDelta(-6.9310, $stops[2]->lat, 0.00001);
        foreach ($stops as $stop) {
            $this->assertMatchesRegularExpression('/^\d{4}$/', $stop->handover_code);
        }
    }

    public function test_house_mode_skips_residents_without_address_and_merges_repeat_participations(): void
    {
        $patungan = $this->fulfilled();
        $withAddress = $this->wargaWithAddress();
        $without = $this->warga();
        $this->participate($patungan, $withAddress);
        $this->participate($patungan, $withAddress, 2);
        $this->participate($patungan, $without);

        $delivery = app(CreateDelivery::class)($patungan, Fulfillment::Rumah);

        $this->assertSame(Fulfillment::Rumah, $delivery->fulfillment);
        $this->assertSame([$withAddress->id], $delivery->stops()->pluck('user_id')->all());
    }

    public function test_house_mode_falls_back_to_posko_when_nobody_has_an_address(): void
    {
        $patungan = $this->fulfilled();
        $this->participate($patungan, $this->warga());

        $delivery = app(CreateDelivery::class)($patungan, Fulfillment::Rumah);

        $this->assertSame(Fulfillment::Posko, $delivery->fulfillment);
        $this->assertSame(1, $delivery->stops()->count());
    }

    public function test_refunded_and_cancelled_participations_get_no_stop(): void
    {
        $patungan = $this->fulfilled();
        $kept = $this->wargaWithAddress();
        $gone = $this->wargaWithAddress(-6.94, 107.61);
        $this->participate($patungan, $kept);
        $this->participate($patungan, $gone)->update(['status' => Participation::REFUNDED]);

        $delivery = app(CreateDelivery::class)($patungan, Fulfillment::Rumah);

        $this->assertSame([$kept->id], $delivery->stops()->pluck('user_id')->all());
    }

    public function test_creating_twice_returns_the_same_delivery_without_new_stops(): void
    {
        $patungan = $this->fulfilled();
        $this->participate($patungan, $this->warga());

        $first = app(CreateDelivery::class)($patungan);
        $second = app(CreateDelivery::class)($patungan->fresh());

        $this->assertSame($first->id, $second->id);
        $this->assertSame(1, Delivery::count());
        $this->assertSame(1, DeliveryStop::count());
    }

    public function test_only_fulfilled_patungan_get_a_delivery(): void
    {
        foreach (['open', 'closed', 'cancelled'] as $status) {
            $patungan = \App\Models\Patungan::findOrFail('gula-1');
            $patungan->update(['status' => $status]);

            try {
                app(CreateDelivery::class)($patungan);
                $this->fail("status {$status} seharusnya ditolak");
            } catch (DeliveryError $e) {
                $this->assertSame('patungan_not_fulfilled', $e->error);
                $this->assertSame(409, $e->status);
            }
        }
        $this->assertSame(0, Delivery::count());
    }

    public function test_cod_amounts_come_only_from_cod_participations(): void
    {
        $patungan = $this->fulfilled();
        $cod = $this->wargaWithAddress();
        $wallet = $this->wargaWithAddress(-6.94, 107.61);
        $this->participate($patungan, $cod, 2, PaymentMethod::Cod);
        $this->participate($patungan, $wallet, 1);

        $house = app(CreateDelivery::class)($patungan, Fulfillment::Rumah);
        $this->assertSame([2 * $patungan->group_price, 0], $house->stops()->pluck('cod_amount')->all());

        $posko = app(CreateDelivery::class)($this->fulfilled('beras-1'));
        $this->assertSame(0, $posko->stops()->sole()->cod_amount);
    }

    public function test_posko_cod_is_the_sum_of_all_cod_participations(): void
    {
        $patungan = $this->fulfilled();
        $this->participate($patungan, $this->warga(), 1, PaymentMethod::Cod);
        $this->participate($patungan, $this->warga(), 2, PaymentMethod::Cod);
        $this->participate($patungan, $this->warga(), 1);

        $delivery = app(CreateDelivery::class)($patungan);

        $this->assertSame(3 * $patungan->group_price, $delivery->stops()->sole()->cod_amount);
    }
}
