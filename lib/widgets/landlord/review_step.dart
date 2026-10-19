import 'package:flutter/material.dart';
import 'package:roost_app/models/listing_review.dart';
import 'package:roost_app/theme/app_colors.dart';

/// The body of the add-property "Review Your Listing" step: a live preview
/// of the listing, one summary row per wizard section with an Edit link, and
/// the publishing disclaimer.
///
/// Stateless: the rows come from a [ListingReview], and Edit links are
/// reported through [onEdit] so the wizard page keeps control of navigation.
class ReviewStep extends StatelessWidget {
  /// Creates the review step.
  const ReviewStep({
    super.key,
    required this.review,
    required this.preview,
    required this.onEdit,
  });

  /// What to show in each summary row.
  final ListingReview review;

  /// The live preview of the listing, shown non-interactive above the rows.
  final Widget preview;

  /// Called with the wizard step index when a row's Edit link is tapped.
  final ValueChanged<int> onEdit;

  static IconData _iconFor(ReviewSection section) {
    return switch (section) {
      ReviewSection.photos => Icons.photo_library_outlined,
      ReviewSection.basics => Icons.home_outlined,
      ReviewSection.location => Icons.location_on_outlined,
      ReviewSection.amenities => Icons.check_circle_outline,
      ReviewSection.contact => Icons.phone_outlined,
      ReviewSection.management => Icons.badge_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IgnorePointer(child: preview),
        const SizedBox(height: 24),
        for (final item in review.items)
          _ReviewRow(
            icon: _iconFor(item.section),
            title: item.title,
            value: item.value,
            isOk: item.isOk,
            badge: item.badge,
            badgeColor: item.badge == null ? null : AppColors.landlordAccent,
            onEdit: () => onEdit(item.section.editStep),
          ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'By publishing you agree to our listing guidelines and confirm\n'
            'this property is available for rent.',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: Colors.grey[700], fontSize: 11, height: 1.5),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Review step row with icon, title, value, and inline edit link.
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.isOk,
    required this.onEdit,
    this.badge,
    this.badgeColor,
  });

  final IconData icon;
  final String title;
  final String value;
  final bool isOk;
  final VoidCallback onEdit;
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceContainerHigh),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 18,
            color: isOk ? Colors.white60 : AppColors.destructive,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                if (badge != null) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 12,
                        color: badgeColor ?? Colors.white54,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        badge!,
                        style: TextStyle(
                          color: badgeColor ?? Colors.white54,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          GestureDetector(
            onTap: onEdit,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text(
                'Edit',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
