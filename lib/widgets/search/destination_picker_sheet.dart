import 'package:flutter/material.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/place_search_service.dart';
import 'package:roost_app/theme/app_colors.dart';

/// Looks up places for [query]. The picker takes this as a parameter so tests
/// can supply their own; the default is [PlaceSearchService.search].
typedef PlaceSearcher = Future<List<Place>> Function(String query);

/// What the user chose in the destination picker.
class DestinationChoice {
  const DestinationChoice.place(this.place);
  const DestinationChoice.currentLocation() : place = null;

  /// The chosen place, or null for "use my current location".
  final Place? place;
}

/// Opens the destination picker. Completes with the user's choice, or null if
/// they dismissed it. [hasDestination] says whether a destination is already
/// chosen, which is when "Use my current location" is offered.
Future<DestinationChoice?> showDestinationPicker(
  BuildContext context, {
  required bool hasDestination,
  PlaceSearcher? search,
}) {
  return showModalBottomSheet<DestinationChoice>(
    context: context,
    backgroundColor: AppColors.surfaceContainer,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) =>
        DestinationPickerSheet(hasDestination: hasDestination, search: search),
  );
}

enum _Phase { idle, loading, results, failed }

/// A sheet for choosing the place to search in: type a city, neighbourhood or
/// country, submit, pick a result. Searches on submit rather than on every
/// keystroke, because the place lookup behind it is rate limited.
class DestinationPickerSheet extends StatefulWidget {
  const DestinationPickerSheet({
    super.key,
    required this.hasDestination,
    this.search,
  });

  final bool hasDestination;
  final PlaceSearcher? search;

  @override
  State<DestinationPickerSheet> createState() => _DestinationPickerSheetState();
}

class _DestinationPickerSheetState extends State<DestinationPickerSheet> {
  static const _minQueryLength = 2;

  final _controller = TextEditingController();
  _Phase _phase = _Phase.idle;
  List<Place> _results = const [];
  String _lastQuery = '';
  String? _message;

  /// Identifies the latest search, so a slow answer to an earlier one cannot
  /// replace the results of the one the user is now waiting for.
  int _generation = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search(String raw) async {
    final query = raw.trim();
    final generation = ++_generation;
    if (query.length < _minQueryLength) {
      setState(() {
        _phase = _Phase.idle;
        _message = 'Type at least $_minQueryLength characters.';
      });
      return;
    }
    setState(() {
      _phase = _Phase.loading;
      _lastQuery = query;
      _message = null;
    });
    final PlaceSearcher searcher = widget.search ?? PlaceSearchService.search;
    try {
      final places = await searcher(query);
      if (!mounted || generation != _generation) return;
      setState(() {
        _results = places;
        _phase = _Phase.results;
      });
    } on ApiException catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _message = e.message;
        _phase = _Phase.failed;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _message =
            "Couldn't search right now. Check your connection and try again.";
        _phase = _Phase.failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Search in',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, color: AppColors.textPrimary),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              style: const TextStyle(color: AppColors.textPrimary),
              decoration: InputDecoration(
                hintText: 'City, neighbourhood or country',
                hintStyle: const TextStyle(color: AppColors.textTertiary),
                filled: true,
                fillColor: AppColors.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  tooltip: 'Search',
                  icon: const Icon(Icons.search, color: AppColors.textPrimary),
                  onPressed: () => _search(_controller.text),
                ),
              ),
            ),
            if (widget.hasDestination)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.my_location,
                  color: AppColors.textPrimary,
                ),
                title: const Text(
                  'Use my current location',
                  style: TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () => Navigator.pop(
                  context,
                  const DestinationChoice.currentLocation(),
                ),
              ),
            const SizedBox(height: 8),
            Flexible(child: SingleChildScrollView(child: _body())),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    switch (_phase) {
      case _Phase.idle:
        return _note(
          _message ?? 'Search for a city, neighbourhood or country.',
        );
      case _Phase.loading:
        return const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(
            child: CircularProgressIndicator(color: AppColors.textPrimary),
          ),
        );
      case _Phase.results:
        if (_results.isEmpty) {
          return _note(
            'No places found for “$_lastQuery”. Check the spelling, or add '
            'the country.',
          );
        }
        return Column(
          children: [
            for (final place in _results)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.place_outlined,
                  color: AppColors.textSecondary,
                ),
                title: Text(
                  place.name,
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
                onTap: () =>
                    Navigator.pop(context, DestinationChoice.place(place)),
              ),
          ],
        );
      case _Phase.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _note(_message ?? "Couldn't search right now."),
            TextButton(
              onPressed: () => _search(_lastQuery),
              child: const Text('Try again'),
            ),
          ],
        );
    }
  }

  Widget _note(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textTertiary, fontSize: 14),
      ),
    );
  }
}
