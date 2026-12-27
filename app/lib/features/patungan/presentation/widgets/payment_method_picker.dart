import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_dimens.dart';
import '../../../../core/format/rupiah.dart';
import '../../domain/payment_options.dart';
import '../payment_messages.dart';

/// Pilihan cara bayar. Hanya metode yang dikenal server yang muncul; yang tidak bisa dipakai
/// ditampilkan mati dengan alasannya, supaya Ibu tahu kenapa, bukan tombol yang diam saja.
class PaymentMethodPicker extends StatelessWidget {
  const PaymentMethodPicker({
    super.key,
    required this.options,
    required this.failed,
    required this.selected,
    required this.pickupPlace,
    required this.onSelect,
    required this.onTopup,
    required this.onRetry,
  });

  /// Null selama belum ada jawaban server.
  final PaymentOptions? options;

  /// Server tidak menjawab: tampilkan galat dan jalan untuk mencoba lagi.
  final bool failed;
  final PaymentMethod? selected;
  final String pickupPlace;
  final ValueChanged<PaymentMethod> onSelect;
  final VoidCallback onTopup;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final o = options;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Bayar dengan',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (failed)
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Metode bayar belum bisa dimuat.',
                  style: TextStyle(
                    fontSize: 14,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
            ],
          )
        else if (o == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Text(
              'Memeriksa metode bayar',
              style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
            ),
          )
        else
          for (final method in PaymentMethod.values)
            if (o.option(method) case final option?)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _MethodTile(
                  selected: selected == method,
                  available: option.available,
                  title: switch (method) {
                    PaymentMethod.wallet => 'Dompet NAURA',
                    PaymentMethod.cod => 'Bayar tunai saat ambil',
                  },
                  lines: [
                    if (method == PaymentMethod.wallet)
                      'Saldo dompet ${formatRupiah(o.balance)}',
                    if (!option.available)
                      unavailableText(o, option)
                    else if (method == PaymentMethod.cod)
                      'Bayar ${formatRupiah(o.amount)} tunai di $pickupPlace',
                  ],
                  action:
                      method == PaymentMethod.wallet &&
                          option.reason == 'insufficient_balance'
                      ? TextButton(
                          onPressed: onTopup,
                          child: const Text('Isi saldo'),
                        )
                      : null,
                  onTap: () => onSelect(method),
                ),
              ),
      ],
    );
  }
}

class _MethodTile extends StatelessWidget {
  const _MethodTile({
    required this.selected,
    required this.available,
    required this.title,
    required this.lines,
    required this.onTap,
    this.action,
  });

  final bool selected;
  final bool available;
  final String title;
  final List<String> lines;
  final VoidCallback onTap;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
        width: selected ? 1.5 : 1,
      ),
    );
    return Semantics(
      container: true,
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: available,
      child: Material(
        color: selected ? AppColors.primarySoft : AppColors.surface,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: available ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.md,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      selected
                          ? Icons.radio_button_checked
                          : available
                          ? Icons.radio_button_unchecked
                          : Icons.block,
                      size: 22,
                      color: available
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: available
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                        for (final line in lines)
                          Text(
                            line,
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 1.35,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ?action,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
