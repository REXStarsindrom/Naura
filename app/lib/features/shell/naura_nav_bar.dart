import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../core/motion/motion.dart';
import '../../core/widgets/press_scale.dart';

typedef NavItem = ({String label, IconData icon, IconData selectedIcon});

/// Navigasi bawah. Satu lingkaran mint meluncur ke tab yang aktif (ciri gerak NAURA).
/// Tab [emphasizedIndex] (Patungan, di tengah) selalu berupa lingkaran hijau penuh karena itu
/// aksi utama aplikasi; saat ia aktif, lingkaran peluncur menyusut masuk ke dalamnya.
class NauraNavBar extends StatelessWidget {
  const NauraNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    required this.emphasizedIndex,
  });

  final List<NavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final int emphasizedIndex;

  static const double height = 72;
  static const double _top = 6;
  static const double _area = 48;
  static const double _bubble = 44;
  static const double _labelHeight = 16;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.scaled(context, Motion.base);
    final gliding = selectedIndex != emphasizedIndex;

    return Material(
      color: AppColors.surface,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          child: SizedBox(
            height: height,
            child: LayoutBuilder(
              builder: (context, box) {
                final slot = box.maxWidth / items.length;
                return Stack(
                  children: [
                    AnimatedPositioned(
                      duration: duration,
                      curve: Motion.settle,
                      left: slot * selectedIndex + (slot - _bubble) / 2,
                      top: _top + (_area - _bubble) / 2,
                      width: _bubble,
                      height: _bubble,
                      child: ExcludeSemantics(
                        child: AnimatedScale(
                          key: const ValueKey('nav-bubble'),
                          scale: gliding ? 1 : 0,
                          duration: duration,
                          curve: Motion.settle,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: AppColors.primarySoft,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          Expanded(
                            child: _Slot(
                              item: items[i],
                              selected: i == selectedIndex,
                              emphasized: i == emphasizedIndex,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Slot extends StatelessWidget {
  const _Slot({
    required this.item,
    required this.selected,
    required this.emphasized,
    required this.onTap,
  });

  final NavItem item;
  final bool selected;
  final bool emphasized;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.scaled(context, Motion.base);
    final color = selected ? AppColors.primary : AppColors.textSecondary;

    final icon = TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: emphasized ? AppColors.textOnPrimary : color),
      duration: duration,
      builder: (_, c, _) =>
          Icon(selected ? item.selectedIcon : item.icon, size: 24, color: c),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: PressScale(
        pressedScale: 0.92,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          focusColor: AppColors.primary.withValues(alpha: 0.16),
          child: Padding(
            padding: const EdgeInsets.only(top: NauraNavBar._top),
            child: Column(
              children: [
                SizedBox(
                  height: NauraNavBar._area,
                  child: Center(
                    child: AnimatedScale(
                      scale: selected ? (emphasized ? 1.06 : 1.1) : 1,
                      duration: duration,
                      curve: Motion.spring,
                      child: emphasized
                          ? DecoratedBox(
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: SizedBox.square(
                                dimension: NauraNavBar._area,
                                child: Center(child: icon),
                              ),
                            )
                          : icon,
                    ),
                  ),
                ),
                SizedBox(
                  height: NauraNavBar._labelHeight,
                  // Label dijaga muat di slot 64 sampai 80 px walau teks sistem diperbesar.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      item.label,
                      maxLines: 1,
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.2),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: selected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        color: color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
