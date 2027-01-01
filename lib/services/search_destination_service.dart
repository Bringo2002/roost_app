import 'dart:convert';

import 'package:roost_app/models/place.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Remembers the place the user chose to search in, so browsing stays where
/// they put it. Nothing else changes it: not a new GPS fix, not restarting the
/// app. Only the user choosing another place, or going back to their current
/// location, does.
class SearchDestinationService {
  SearchDestinationService._();

  static const _key = 'search_destination';

  /// The saved destination, or null when the user has not chosen one (search
  /// around their current location). A saved value that cannot be read is
  /// dropped rather than kept, so one bad write cannot leave the user stuck
  /// on a destination they cannot see or change.
  static Future<Place?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      return Place.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      await prefs.remove(_key);
      return null;
    }
  }

  static Future<void> save(Place place) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(place.toJson()));
  }

  /// Back to searching around the user's current location.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
