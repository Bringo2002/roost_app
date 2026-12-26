import 'package:flutter/material.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/availability_service.dart';
import 'package:roost_app/theme/app_colors.dart';

bool _isShowing = false;

/// Asks the landlord whether listing [propertyId] is still available and
/// sends the answer. [details] is the notification text, which names it.
/// Does nothing when the sheet is already open.
Future<void> showAvailabilitySheet(
  BuildContext context, {
  required int propertyId,
  String? details,
}) async {
  if (_isShowing) return;
  _isShowing = true;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final l10n = AppLocalizations.of(context)!;
  try {
    final available = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) =>
          _AvailabilitySheet(propertyId: propertyId, details: details),
    );
    if (available == null) return;
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          available ? l10n.availabilityConfirmed : l10n.availabilityRented,
        ),
      ),
    );
  } finally {
    _isShowing = false;
  }
}

class _AvailabilitySheet extends StatefulWidget {
  const _AvailabilitySheet({required this.propertyId, this.details});

  final int propertyId;
  final String? details;

  @override
  State<_AvailabilitySheet> createState() => _AvailabilitySheetState();
}

class _AvailabilitySheetState extends State<_AvailabilitySheet> {
  bool _sending = false;
  String? _error;

  Future<void> _answer({required bool available}) async {
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (available) {
        await AvailabilityService.confirm(widget.propertyId);
      } else {
        await AvailabilityService.markRented(widget.propertyId);
      }
      if (mounted) Navigator.pop(context, available);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final details = widget.details;
    final error = _error;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.availabilityQuestion,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (details != null && details.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(details, style: const TextStyle(color: Colors.grey)),
            ],
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(error, style: const TextStyle(color: AppColors.error)),
            ],
            const SizedBox(height: 16),
            if (_sending)
              const Center(child: CircularProgressIndicator())
            else ...[
              ElevatedButton(
                onPressed: () => _answer(available: true),
                child: Text(l10n.availabilityStillAvailable),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => _answer(available: false),
                child: Text(l10n.availabilityMarkRented),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
