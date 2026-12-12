import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/theme/app_colors.dart';

class FairPriceIndicator extends StatelessWidget {
  const FairPriceIndicator({super.key, required this.property});

  final Property property;

  static const double _neutralBandPercent = 15;

  @override
  Widget build(BuildContext context) {
    final avg = property.priceComparisonAverage;
    final sampleSize = property.priceComparisonSampleSize;
    final diff = property.priceComparisonPercentDiff;
    if (avg == null || diff == null || sampleSize == null || sampleSize == 0) {
      return const SizedBox.shrink();
    }

    final l10n = AppLocalizations.of(context)!;
    final IconData icon;
    final String label;
    if (diff <= -_neutralBandPercent) {
      icon = Icons.arrow_downward;
      label = l10n.propertyDetailFairPriceBelow(diff.abs().round());
    } else if (diff >= _neutralBandPercent) {
      icon = Icons.arrow_upward;
      label = l10n.propertyDetailFairPriceAbove(diff.round());
    } else {
      icon = Icons.check;
      label = l10n.propertyDetailFairPriceInLine;
    }

    // Clamp between -50% and +50% for the slider position
    final clampedDiff = diff.clamp(-50.0, 50.0);
    // Convert to 0.0 -> 1.0 (0.0 is -50%, 1.0 is +50%)
    final alignment = (clampedDiff + 50) / 100;

    void showDetails() {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            // The same formatter as every other price in the app: the active
            // country's currency symbol and number grouping.
            l10n.propertyDetailFairPriceBasis(sampleSize, CountryService.price(avg)),
            style: const TextStyle(fontSize: 13),
          ),
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    // One button for a screen reader, announcing the same sentence a sighted
    // user reads. The gradient bar, its marker and the "Cheaper / More
    // expensive" end labels only illustrate that sentence, so they are
    // excluded rather than read out as three disconnected fragments.
    //
    // There is no top padding: the badge row above already ends in 8px of
    // touch-target slack, which supplies the gap this padding used to.
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: label,
      onTap: showDetails,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: showDetails,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.grey400, size: 14),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(color: AppColors.grey400, fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              height: 6,
              width: double.infinity,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(3),
                gradient: const LinearGradient(
                  colors: [AppColors.success, AppColors.warning, AppColors.error],
                ),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: -4,
                    child: Align(
                      alignment: FractionalOffset(alignment, 0),
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.black, width: 2),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.black.withAlpha(77),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  l10n.propertyDetailFairPriceCheaper,
                  style: const TextStyle(color: AppColors.textTertiary, fontSize: 10),
                ),
                Text(
                  l10n.propertyDetailFairPriceMoreExpensive,
                  style: const TextStyle(color: AppColors.textTertiary, fontSize: 10),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
