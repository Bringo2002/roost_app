import 'package:flutter/material.dart';
import 'package:roost_app/utils/search_sort_params.dart';

/// The "Sort by" choice in the Search filter sheet: one chip per order, with
/// exactly one selected. Styled like the sheet's other chip rows.
///
/// Nearest-first needs the user's position. Without one the server falls back
/// to newest-first, so rather than offer a "Nearest" that would not be nearest,
/// the chip is left out and Newest is shown as selected when [selected] is
/// [SearchSort.nearest].
class SortPicker extends StatelessWidget {
  const SortPicker({
    super.key,
    required this.selected,
    required this.hasPosition,
    required this.onChanged,
  });

  final SearchSort selected;
  final bool hasPosition;
  final ValueChanged<SearchSort> onChanged;

  static const _labels = <SearchSort, String>{
    SearchSort.nearest: 'Nearest',
    SearchSort.recommended: 'Recommended',
    SearchSort.newest: 'Newest',
    SearchSort.priceLow: 'Price: low to high',
    SearchSort.priceHigh: 'Price: high to low',
  };

  @override
  Widget build(BuildContext context) {
    final shown = !hasPosition && selected == SearchSort.nearest
        ? SearchSort.newest
        : selected;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final sort in SearchSort.values)
          if (hasPosition || sort != SearchSort.nearest)
            ChoiceChip(
              label: Text(
                _labels[sort]!,
                style: TextStyle(
                  color: sort == shown ? Colors.black : Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              selected: sort == shown,
              selectedColor: Colors.white,
              backgroundColor: Colors.black,
              onSelected: (_) => onChanged(sort),
            ),
      ],
    );
  }
}
