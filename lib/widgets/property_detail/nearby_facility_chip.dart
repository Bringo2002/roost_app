import 'package:flutter/material.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/utils/maps_navigation.dart';

/// One nearby place (supermarket / pharmacy / mall / hospital / school /
/// bus station / bank / restaurant / police / gas station / major road)
/// as a tappable full-width pill: a round category icon, the place name and
/// its distance ("600m"). Tapping opens Google Maps directions to it.
///
/// Screen readers hear one button with the category spelled out, for example
/// "Mall, 600m from TRM Mall", since the icon is the only visible category.
/// Localized, and safe for long names (wraps to two lines, then ellipsizes)
/// and large text.
class NearbyFacilityChip extends StatelessWidget {
  final NearbyFacility facility;

  const NearbyFacilityChip({super.key, required this.facility});

  static IconData _icon(String category) => switch (category) {
        'supermarket' => Icons.local_grocery_store_outlined,
        'pharmacy' => Icons.local_pharmacy_outlined,
        'mall' => Icons.shopping_bag_outlined,
        'hospital' => Icons.local_hospital_outlined,
        'school' => Icons.school_outlined,
        'bus_station' => Icons.directions_bus_outlined,
        'bank' => Icons.account_balance_outlined,
        'restaurant' => Icons.restaurant_outlined,
        'police' => Icons.local_police_outlined,
        'gas_station' => Icons.local_gas_station_outlined,
        'road' => Icons.add_road_outlined,
        _ => Icons.place_outlined,
      };

  static String _categoryLabel(AppLocalizations l10n, String category) => switch (category) {
        'supermarket' => l10n.nearbyFacilityCategorySupermarket,
        'pharmacy' => l10n.nearbyFacilityCategoryPharmacy,
        'mall' => l10n.nearbyFacilityCategoryMall,
        'hospital' => l10n.nearbyFacilityCategoryHospital,
        'school' => l10n.nearbyFacilityCategorySchool,
        'bus_station' => l10n.nearbyFacilityCategoryBusStation,
        'bank' => l10n.nearbyFacilityCategoryBank,
        'restaurant' => l10n.nearbyFacilityCategoryRestaurant,
        'police' => l10n.nearbyFacilityCategoryPolice,
        'gas_station' => l10n.nearbyFacilityCategoryGasStation,
        'road' => l10n.nearbyFacilityCategoryRoad,
        _ => l10n.nearbyFacilityCategoryOther,
      };

  static String _distance(AppLocalizations l10n, NearbyFacility f) {
    // Round first, then pick the unit: 999.6m must read "1.0km", not "1000m".
    final meters = f.distanceMeters.round();
    return meters < 1000
        ? l10n.nearbyFacilityDistanceMeters(meters)
        : l10n.nearbyFacilityDistanceKm((f.distanceMeters / 1000).toStringAsFixed(1));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = l10n.nearbyFacilityLabel(_distance(l10n, facility), facility.name);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(32),
      side: BorderSide(color: AppColors.glassBorder),
    );
    return Semantics(
      button: true,
      label: '${_categoryLabel(l10n, facility.category)}, $label',
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: ShapeDecoration(
            shape: shape,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.glassSheen, AppColors.glassSheenEnd],
            ),
          ),
          child: InkWell(
            customBorder: shape,
            onTap: () => launchGoogleMapsNavigation(
              context,
              lat: facility.latitude,
              lng: facility.longitude,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
                child: Row(
                  children: [
                    _IconBadge(icon: _icon(facility.category)),
                    const SizedBox(width: 12),
                    Container(width: 1, height: 28, color: AppColors.glassBorder),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        facility.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _distance(l10n, facility),
                      style: const TextStyle(color: AppColors.grey300, fontSize: 15),
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.grey400, size: 22),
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

/// The round icon at the start of a row: a dark disc with a hairline ring.
class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.surface,
        border: Border.all(color: AppColors.glassBorder),
      ),
      child: Icon(icon, color: AppColors.white, size: 22),
    );
  }
}
