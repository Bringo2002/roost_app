import 'package:roost_app/utils/server_time.dart';

class User {
  final int id;
  final String name;
  final String email;
  final String role;

  /// Contact number, shown in the chat contact-info sheet. Null for
  /// contexts that don't send it (e.g. a property listing's owner
  /// summary uses its own separate landlordPhone field instead).
  final String? phone;

  /// Profile picture / avatar URL. Null if user has not uploaded one yet.
  final String? avatarUrl;

  /// Last time this user made an authenticated request, refreshed
  /// automatically server-side. Used to derive online / last-seen status;
  /// null if the user has never made an authenticated request yet.
  final DateTime? lastActiveAt;

  /// Human-readable response-time label, e.g. "2 hours" or "a few minutes".
  /// Populated for property owners shown on listing detail pages; null
  /// when the backend does not supply it.
  final String? responseTime;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
    this.lastActiveAt,
    this.responseTime,
  });

  /// True if the user was active recently enough to be considered online.
  bool get isOnline {
    if (lastActiveAt == null) return false;
    return DateTime.now().difference(lastActiveAt!) < const Duration(seconds: 45);
  }

  /// This user refreshed with what a public profile carries: name, role,
  /// avatar and last-active time.
  ///
  /// A public profile has no phone or email, so those stay as they were
  /// rather than being wiped by the refresh.
  User updatedFromProfile(User profile) {
    return User(
      id: id,
      name: profile.name,
      email: email,
      role: profile.role,
      phone: phone,
      avatarUrl: profile.avatarUrl,
      lastActiveAt: profile.lastActiveAt,
      responseTime: responseTime,
    );
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      phone: json['phone']?.toString(),
      avatarUrl: json['avatarUrl']?.toString() ?? json['profilePicUrl']?.toString(),
      lastActiveAt: parseServerDateTime(json['lastActiveAt']?.toString()),
      responseTime: json['responseTime']?.toString(),
    );
  }
}
