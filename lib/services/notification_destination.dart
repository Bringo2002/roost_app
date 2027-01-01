import 'package:flutter/material.dart';
import 'package:roost_app/models/my_listings_page.dart';
import 'package:roost_app/pages/landlord/landlord_dashboard_page.dart';
import 'package:roost_app/pages/landlord/landlord_verification_hub_page.dart';
import 'package:roost_app/pages/profile/applications_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/theme/app_colors.dart';

/// Where notifications about applications and the account lead.
class NotificationDestination {
  NotificationDestination._();

  /// Opens the destination for [data]. Returns false, having done nothing,
  /// when this is not one of those notifications.
  static bool open(
    BuildContext context,
    Map<String, dynamic>? data, {
    required String title,
    required String body,
  }) {
    switch (data?['type']) {
      case 'application_status_update':
        _push(context, const ApplicationsPage());
      case 'identity_verified' || 'identity_rejected':
        _push(context, const LandlordVerificationHubPage());
      case 'application_received':
        final id = int.tryParse('${data?['propertyId']}');
        if (id == null) return false;
        _showApplications(context, id);
      // Nothing to open for these, so show the whole message.
      case 'account_disabled' || 'account_locked' || 'listing_removed':
        _showMessage(context, title, body);
      default:
        return false;
    }
    return true;
  }

  static void _push(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
  }

  static void _showMessage(BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(MaterialLocalizations.of(dialog).okButtonLabel),
          ),
        ],
      ),
    );
  }

  static Future<void> _showApplications(BuildContext context, int id) async {
    try {
      final listing = PropertyListItem.fromJson(
        await ApiService.get('/api/properties/$id') as Map<String, dynamic>,
      );
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.surface,
        isScrollControlled: true,
        builder: (_) => DraggableScrollableSheet(
          initialChildSize: 0.65,
          maxChildSize: 0.92,
          minChildSize: 0.45,
          expand: false,
          builder: (_, controller) => ApplicationsBottomSheet(
            property: listing,
            scrollController: controller,
          ),
        ),
      );
    } catch (e) {
      debugPrint('NotificationDestination: failed to open applications: $e');
    }
  }
}
