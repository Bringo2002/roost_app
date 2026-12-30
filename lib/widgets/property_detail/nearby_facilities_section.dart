import 'package:flutter/material.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/theme/app_text_styles.dart';
import 'package:roost_app/widgets/property_detail/nearby_facility_chip.dart';

/// The "Nearby" block on the listing page: a header (pin badge, title and a
/// one-line explainer) above one [NearbyFacilityChip] row per place, in the
/// order given (the caller passes them nearest first). Draws nothing for an
/// empty list.
class NearbyFacilitiesSection extends StatelessWidget {
  const NearbyFacilitiesSection({super.key, required this.facilities});

  final List<NearbyFacility> facilities;

  /// Above this text scale the header drops its decorative rule, so the title
  /// keeps the whole line instead of sharing it.
  static const double _ruleMaxTextScale = 1.3;

  @override
  Widget build(BuildContext context) {
    if (facilities.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final showRule = MediaQuery.textScalerOf(context).scale(1) <= _ruleMaxTextScale;

    final title = Semantics(
      container: true,
      header: true,
      label: l10n.nearbyFacilitiesSectionTitle,
      excludeSemantics: true,
      child: Text(
        l10n.nearbyFacilitiesSectionTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.sectionHeader.copyWith(fontSize: 24),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const _PinBadge(),
            const SizedBox(width: 12),
            ExcludeSemantics(
              child: Container(width: 1, height: 44, color: AppColors.glassBorder),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showRule)
                    Row(
                      children: [
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 160), child: title),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ExcludeSemantics(
                            child: Container(height: 1, color: AppColors.glassBorder),
                          ),
                        ),
                      ],
                    )
                  else
                    title,
                  const SizedBox(height: 2),
                  Text(
                    l10n.nearbyFacilitiesSectionSubtitle,
                    style: const TextStyle(color: AppColors.textTertiary, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (final facility in facilities)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: NearbyFacilityChip(facility: facility),
          ),
      ],
    );
  }
}

/// The header's round pin badge: a dark disc with a hairline ring.
class _PinBadge extends StatelessWidget {
  const _PinBadge();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surface,
          border: Border.all(color: AppColors.glassBorder),
        ),
        child: const Icon(Icons.location_on_rounded, color: AppColors.white, size: 28),
      ),
    );
  }
}
