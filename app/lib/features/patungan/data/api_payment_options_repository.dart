import '../../../core/network/api_client.dart';
import '../domain/payment_options.dart';

class ApiPaymentOptionsRepository implements PaymentOptionsRepository {
  const ApiPaymentOptionsRepository(this._api);

  final ApiClient _api;

  @override
  Future<PaymentOptions> options(String patunganId, int qty) async {
    final json = await _api.get(
      '$apiV1/patungan/$patunganId/payment-options?qty=$qty',
    ) as Map<String, dynamic>;
    return PaymentOptions.fromJson(json);
  }
}
