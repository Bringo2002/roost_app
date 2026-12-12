import 'package:flutter/material.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/l10n/property_labels.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/theme/app_colors.dart';

/// The three quick-stat cards (bedrooms, bathrooms, house type) shown
/// under the verification badges.
class QuickStatsRow extends StatelessWidget {
  const QuickStatsRow({super.key, required this.property});

  final Property property;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Row(
      children: [
        _buildAnimatedCard(
          icon: Icons.king_bed_outlined,
          value: property.bedrooms,
          isNumeric: property.bedrooms > 0,
          labelBuilder: (val) => val <= 0 ? property.bedroomLabel(l10n) : l10n.propertyBedroomCount(val),
          subtitle: 'Bedrooms',
        ),
        const SizedBox(width: 10),
        _buildAnimatedCard(
          icon: Icons.bathtub_outlined,
          value: property.bathrooms,
          isNumeric: true,
          labelBuilder: (val) => '$val Bath',
          subtitle: 'Bathrooms',
        ),
        const SizedBox(width: 10),
        _QuickStatCard(
          icon: Icons.home_work_outlined,
          title: property.houseType.isNotEmpty ? property.houseType : 'Apartment',
          subtitle: 'Type',
        ),
      ],
    );
  }

  Widget _buildAnimatedCard({
    required IconData icon,
    required int value,
    required bool isNumeric,
    required String Function(int) labelBuilder,
    required String subtitle,
  }) {
    if (!isNumeric) {
      return _QuickStatCard(
        icon: icon,
        title: labelBuilder(value),
        subtitle: subtitle,
      );
    }
    // The value counts up from 0 on screen. A screen reader would otherwise
    // re-read it as it changes, so the card is read once, with the final value.
    return Expanded(
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: '${labelBuilder(value)}, $subtitle',
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Icon(icon, color: AppColors.white, size: 22),
              const SizedBox(height: 8),
              TweenAnimationBuilder<int>(
                tween: IntTween(begin: 0, end: value),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOut,
                builder: (context, val, _) {
                  return Text(
                    labelBuilder(val),
                    style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  );
                },
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: AppColors.textTertiary, fontSize: 11), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickStatCard extends StatelessWidget {
  const _QuickStatCard({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    // Read as one stop ("Apartment, Type"), like the count-up cards above.
    return Expanded(
      child: Semantics(
        container: true,
        excludeSemantics: true,
        label: '$title, $subtitle',
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Icon(icon, color: AppColors.white, size: 22),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: AppColors.textTertiary, fontSize: 11), textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
