import 'package:flutter/material.dart';
import 'package:roost_app/theme/app_colors.dart';

/// A rounded pill with a leading 3D icon and a label, used for the quick
/// filters under the search bar (the Airbnb "All / Homes / ..." look), in
/// white on the app's black background. Selected: pure white with a green
/// border and a bold label.
///
/// The selected state is announced to screen readers, the hit target is at
/// least 44 high, and the colour change is animated.
class QuickFilterPill extends StatelessWidget {
  const QuickFilterPill({
    super.key,
    required this.assetPath,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// A 3D icon image under assets/quick_filters/.
  final String assetPath;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(28),
      side: BorderSide(
        color: selected ? AppColors.verified : const Color(0xFFE4E4E7),
        width: selected ? 2 : 1,
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          // A dark shadow disappears on the black screen, so the lift
          // comes from a soft light glow instead.
          boxShadow: [
            BoxShadow(
              color: selected ? const Color(0x4D10B981) : const Color(0x26FFFFFF),
              blurRadius: 12,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: selected ? AppColors.white : const Color(0xFFF4F4F5),
          shape: shape,
          child: InkWell(
            customBorder: shape,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      assetPath,
                      width: 30,
                      height: 30,
                      filterQuality: FilterQuality.medium,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      label,
                      style: TextStyle(
                        color: selected ? AppColors.black : const Color(0xFF27272A),
                        fontSize: 14,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
