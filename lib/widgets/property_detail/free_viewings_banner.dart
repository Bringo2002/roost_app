import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roost_app/controllers/property_detail_controller.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/property_detail/report_viewing_fee_sheet.dart';

/// The "Roost prohibits charging for viewings" trust banner. Previously
/// teal-accented (`AppColors.landlordAccent`) -- now a plain white-bordered
/// card, consistent with the rest of the monochrome trust UI.
///
/// Takes a [PropertyDetailController] so the report flows through the
/// same centralised API layer as every other action on the detail page.
class FreeViewingsBanner extends StatelessWidget {
  const FreeViewingsBanner({super.key, required this.controller});

  final PropertyDetailController controller;

  void _report(BuildContext context) {
    HapticFeedback.lightImpact();
    ReportViewingFeeSheet.show(context, controller);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.white, size: 22),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '100% Free Viewings Guarantee',
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Roost prohibits charging for property viewings. Report any fees.',
                  style: TextStyle(color: AppColors.grey400, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // A Material button: it is a button for assistive technology and is
          // hit-testable over a 48px area (`padded`) while the pill itself
          // stays compact. The name says what is being reported, since
          // "Report" alone is ambiguous when read out of context.
          Semantics(
            container: true,
            button: true,
            excludeSemantics: true,
            label: 'Report a viewing fee',
            onTap: () => _report(context),
            child: OutlinedButton(
              onPressed: () => _report(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.white,
                side: const BorderSide(color: AppColors.grey600),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.padded,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
              ),
              child: const Text('Report'),
            ),
          ),
        ],
      ),
    );
  }
}
