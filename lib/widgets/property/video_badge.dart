import 'package:flutter/material.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/property_detail/video_labels.dart';

/// Marks a listing card whose listing has a video tour, in the same dark pill
/// style as the card's other photo overlays. Decorative: the card reads it out
/// as "Has a video tour" and it takes no taps of its own.
class VideoBadge extends StatelessWidget {
  const VideoBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: VideoLabels.badgeSemantics,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.black.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.grey600, width: 1),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.play_arrow_rounded, color: AppColors.white, size: 14),
            SizedBox(width: 4),
            Text(
              VideoLabels.badge,
              style: TextStyle(color: AppColors.white, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
