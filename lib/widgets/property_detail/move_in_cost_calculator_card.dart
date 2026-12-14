import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/theme/app_colors.dart';

// ──────────────────────────────────────────────────────────────────────────────
// Design tokens
// ──────────────────────────────────────────────────────────────────────────────

const _kCardRadius = 22.0;
const _kIconContainerSize = 38.0;
const _kExpenseIconSize = 34.0;

/// Breaks down what a tenant actually needs saved up before signing --
/// rent, deposit, and recurring fees -- with a toggle between the
/// initial move-in number and a projected total over 6 or 12 months.
class MoveInCostCalculatorCard extends StatefulWidget {
  const MoveInCostCalculatorCard({super.key, required this.property});

  final Property property;

  @override
  State<MoveInCostCalculatorCard> createState() => _MoveInCostCalculatorCardState();
}

class _MoveInCostCalculatorCardState extends State<MoveInCostCalculatorCard> {
  int _leaseDurationMonths = 1; // 1 = initial move-in, 6, 12

  static final _currencyFormat = NumberFormat('#,##0', 'en_US');

  String _formatCurrency(double amount) {
    final symbol = CountryService.config.currencySymbol;
    return '$symbol ${_currencyFormat.format(amount)}';
  }

  /// Returns formatted currency (scaled by the selected duration) if
  /// amount > 0, otherwise the localized "Not specified".
  String _formatOrNotSpecified(AppLocalizations l10n, double amount) {
    if (amount <= 0) return l10n.moveInNotSpecified;
    return _formatCurrency(amount * _leaseDurationMonths);
  }

  String _rentRowTitle(AppLocalizations l10n) =>
      _leaseDurationMonths == 1 ? l10n.moveInRentFirstMonth : l10n.moveInRentMonths(_leaseDurationMonths);

  String _totalLabel(AppLocalizations l10n) =>
      _leaseDurationMonths == 1 ? l10n.moveInTotalInitial : l10n.moveInTotalProjected(_leaseDurationMonths);

  double get _displayTotal {
    final p = widget.property;
    if (_leaseDurationMonths == 1) return p.totalInitialMoveInCost;
    // Deposit is paid once; rent and recurring utility costs scale
    // with the selected duration. Note: totalMonthlyUtilityCost
    // already includes base rent — see Property model.
    return (p.price * p.depositMonths) +
        (p.totalMonthlyUtilityCost * _leaseDurationMonths);
  }

  void _copySummaryToClipboard() {
    final l10n = AppLocalizations.of(context)!;
    final p = widget.property;
    final electricity = p.electricityType;

    // Same wording as the rows on screen, so the shared text matches what
    // the tenant was looking at.
    final text = '''
${l10n.moveInSummaryHeader(p.title, p.location)}
------------------------------------------------
• ${_rentRowTitle(l10n)}: ${_formatCurrency(p.price * _leaseDurationMonths)}
• ${l10n.moveInSummaryDeposit(p.depositMonths)}: ${_formatCurrency(p.price * p.depositMonths)}
• ${l10n.moveInWaterTitle}: ${_formatOrNotSpecified(l10n, p.waterFee)}
• ${l10n.moveInGarbageTitle}: ${_formatOrNotSpecified(l10n, p.garbageFee)}
• ${l10n.moveInServiceTitle}: ${_formatOrNotSpecified(l10n, p.serviceCharge)}
• ${l10n.moveInElectricityTitle}: ${_electricitySubtitle(l10n, electricity)}
------------------------------------------------
💰 ${_totalLabel(l10n).toUpperCase()}: ${_formatCurrency(_displayTotal)}

${l10n.moveInSummaryFooter}
''';

    HapticFeedback.lightImpact();
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(l10n.moveInCopied),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final p = widget.property;
    final deposit = p.price * p.depositMonths;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(_kCardRadius),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ──────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 12, 0),
            child: Row(
              children: [
                // Tinted icon container
                Container(
                  width: _kIconContainerSize,
                  height: _kIconContainerSize,
                  decoration: BoxDecoration(
                    color: AppColors.white.withAlpha(12),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.white.withAlpha(25)),
                  ),
                  child: const Icon(
                    Icons.calculate_rounded,
                    color: AppColors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.moveInTitle,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.moveInSubtitle,
                        style: const TextStyle(
                          color: AppColors.textTertiary,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                // Copy button: compact 32px look inside a 44px touch target,
                // named for screen readers (it is an icon only).
                Semantics(
                  container: true,
                  button: true,
                  excludeSemantics: true,
                  label: l10n.moveInCopyLabel,
                  onTap: _copySummaryToClipboard,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _copySummaryToClipboard,
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.grey800,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.copy_rounded, color: AppColors.grey300, size: 16),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Duration selector ───────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.black,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  _DurationTab(
                    label: l10n.moveInTabMoveIn,
                    isSelected: _leaseDurationMonths == 1,
                    onTap: () => setState(() => _leaseDurationMonths = 1),
                  ),
                  _DurationTab(
                    label: l10n.moveInTab6Months,
                    isSelected: _leaseDurationMonths == 6,
                    onTap: () => setState(() => _leaseDurationMonths = 6),
                  ),
                  _DurationTab(
                    label: l10n.moveInTab1Year,
                    isSelected: _leaseDurationMonths == 12,
                    onTap: () => setState(() => _leaseDurationMonths = 12),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          // ── Animated content ────────────────────────────────────────
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            switchInCurve: Curves.easeOut,
            switchOutCurve: Curves.easeIn,
            child: Padding(
              key: ValueKey(_leaseDurationMonths),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Total panel ─────────────────────────────────────
                  _TotalPanel(
                    label: _totalLabel(l10n),
                    amount: _displayTotal,
                    suffix: _leaseDurationMonths == 1
                        ? l10n.moveInSuffixInitial
                        : l10n.moveInSuffixOver(_leaseDurationMonths),
                    formatCurrency: _formatCurrency,
                  ),

                  const SizedBox(height: 20),

                  // ── Section header ──────────────────────────────────
                  Row(
                    children: [
                      Container(
                        width: 3,
                        height: 14,
                        decoration: BoxDecoration(
                          color: AppColors.grey500,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.moveInBreakdownHeading.toUpperCase(),
                          style: const TextStyle(
                            color: AppColors.textTertiary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // ── Line items ──────────────────────────────────────
                  _ExpenseRow(
                    icon: Icons.home_rounded,
                    title: _rentRowTitle(l10n),
                    subtitle: l10n.moveInRentSubtitle,
                    amount: _formatCurrency(p.price * _leaseDurationMonths),
                  ),

                  _ExpenseRow(
                    icon: Icons.lock_rounded,
                    title: l10n.moveInDepositTitle,
                    subtitle: l10n.moveInDepositSubtitle(p.depositMonths),
                    amount: _formatCurrency(deposit),
                  ),

                  _ExpenseRow(
                    icon: Icons.water_drop_rounded,
                    title: l10n.moveInWaterTitle,
                    subtitle: l10n.moveInWaterSubtitle,
                    amount: _formatOrNotSpecified(l10n, p.waterFee),
                    isDimmed: p.waterFee <= 0,
                    isNotSpecified: p.waterFee <= 0,
                  ),

                  _ExpenseRow(
                    icon: Icons.delete_outline_rounded,
                    title: l10n.moveInGarbageTitle,
                    subtitle: l10n.moveInGarbageSubtitle,
                    amount: _formatOrNotSpecified(l10n, p.garbageFee),
                    isDimmed: p.garbageFee <= 0,
                    isNotSpecified: p.garbageFee <= 0,
                  ),

                  _ExpenseRow(
                    icon: Icons.shield_outlined,
                    title: l10n.moveInServiceTitle,
                    subtitle: l10n.moveInServiceSubtitle,
                    amount: _formatOrNotSpecified(l10n, p.serviceCharge),
                    isDimmed: p.serviceCharge <= 0,
                    isNotSpecified: p.serviceCharge <= 0,
                  ),

                  _ExpenseRow(
                    icon: Icons.bolt_rounded,
                    title: l10n.moveInElectricityTitle,
                    subtitle: _electricitySubtitle(l10n, p.electricityType),
                    amount: _electricityAmount(l10n, p.electricityType),
                    isDimmed: p.electricityType.toLowerCase() != 'included',
                    isLast: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _electricitySubtitle(AppLocalizations l10n, String type) => switch (type.toLowerCase()) {
        'tokens' => l10n.moveInElectricityTokens,
        'included' => l10n.moveInElectricityIncluded,
        _ => l10n.moveInElectricityPostpaid,
      };

  static String _electricityAmount(AppLocalizations l10n, String type) => switch (type.toLowerCase()) {
        'included' => l10n.moveInElectricityAmountIncluded,
        _ => l10n.moveInElectricityAmountUsage,
      };
}

// ──────────────────────────────────────────────────────────────────────────────
// Duration tab
// ──────────────────────────────────────────────────────────────────────────────

class _DurationTab extends StatelessWidget {
  const _DurationTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    void select() {
      HapticFeedback.selectionClick();
      onTap();
    }

    // One button named by its text; the selected state is announced too.
    return Expanded(
      child: Semantics(
        container: true,
        button: true,
        selected: isSelected,
        excludeSemantics: true,
        label: label,
        onTap: select,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: select,
            borderRadius: BorderRadius.circular(10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? AppColors.black : AppColors.grey400,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Total panel
// ──────────────────────────────────────────────────────────────────────────────

class _TotalPanel extends StatelessWidget {
  const _TotalPanel({
    required this.label,
    required this.amount,
    required this.suffix,
    required this.formatCurrency,
  });

  final String label;
  final double amount;
  final String suffix;
  final String Function(double) formatCurrency;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.white.withAlpha(10),
            AppColors.white.withAlpha(4),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.grey700),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.grey400,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // The figure animates toward the total on screen; a screen reader
          // gets the final amount once instead of every in-between value.
          Semantics(
            container: true,
            excludeSemantics: true,
            label: formatCurrency(amount),
            child: TweenAnimationBuilder<double>(
              key: ValueKey(amount),
              tween: Tween(begin: amount * 0.8, end: amount),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOutCubic,
              builder: (context, val, _) => Text(
                formatCurrency(val),
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            suffix,
            style: const TextStyle(color: AppColors.textTertiary, fontSize: 12),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.grey800.withAlpha(150),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info_outline, color: AppColors.grey500, size: 11),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    AppLocalizations.of(context)!.moveInExcludesElectricity,
                    style: const TextStyle(
                      color: AppColors.textTertiary,
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Expense row
// ──────────────────────────────────────────────────────────────────────────────

class _ExpenseRow extends StatelessWidget {
  const _ExpenseRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.isDimmed = false,
    this.isNotSpecified = false,
    this.isLast = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String amount;
  final bool isDimmed;

  /// The landlord gave no figure: [amount] is the localized "Not specified"
  /// text, drawn as a muted pill.
  final bool isNotSpecified;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              // Icon container — dimmed items get a lighter treatment
              Container(
                width: _kExpenseIconSize,
                height: _kExpenseIconSize,
                decoration: BoxDecoration(
                  color: isDimmed
                      ? AppColors.grey800.withAlpha(120)
                      : AppColors.grey800,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: isDimmed ? AppColors.grey600 : AppColors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: isDimmed
                            ? AppColors.textTertiary
                            : AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: isDimmed ? AppColors.grey600 : AppColors.grey400,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Amount — "Not specified" gets a muted pill style
              if (isNotSpecified)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.grey800.withAlpha(120),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    amount,
                    style: const TextStyle(
                      color: AppColors.grey600,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
              else
                Flexible(
                  flex: 0,
                  child: Text(
                    amount,
                    style: TextStyle(
                      color: isDimmed ? AppColors.textTertiary : AppColors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
        ),
        if (!isLast)
          Divider(
            height: 1,
            color: AppColors.grey800.withAlpha(120),
            indent: _kExpenseIconSize + 12,
          ),
      ],
    );
  }
}
