import 'package:flutter/material.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/theme/app_colors.dart';

/// Card inviting a tenant who applied for a listing to say whether it matched
/// what was advertised. [onConfirm] opens the community check sheet.
class CommunityCheckPrompt extends StatelessWidget {
  const CommunityCheckPrompt({super.key, required this.onConfirm});

  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.propertyDetailCommunityCheckTitle,
            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.propertyDetailCommunityCheckBody,
            style: const TextStyle(color: AppColors.grey400, fontSize: 12),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onConfirm,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.white,
                side: const BorderSide(color: AppColors.grey700),
                padding: const EdgeInsets.symmetric(vertical: 12),
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(l10n.propertyDetailCommunityCheckConfirm),
            ),
          ),
        ],
      ),
    );
  }
}
