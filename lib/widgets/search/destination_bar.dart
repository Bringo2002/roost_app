import 'package:flutter/material.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/theme/app_colors.dart';

/// Says where the Search page is searching, and opens the picker to change it.
///
/// Reads "Searching in London, ..." when the user chose a place, "Searching
/// near you" when it is following their location, and "Choose where to
/// search" when there is neither, so they are never left with results and no
/// idea what area they are for.
class DestinationBar extends StatelessWidget {
  const DestinationBar({
    super.key,
    required this.destination,
    required this.hasCurrentLocation,
    required this.onTap,
  });

  final Place? destination;
  final bool hasCurrentLocation;
  final VoidCallback onTap;

  String get _label {
    final place = destination;
    if (place != null) return 'Searching in ${place.name}';
    return hasCurrentLocation ? 'Searching near you' : 'Choose where to search';
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      hint: 'Change where to search',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              const Icon(
                Icons.place_outlined,
                size: 18,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.expand_more,
                size: 18,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
