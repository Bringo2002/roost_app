import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/theme/app_colors.dart';

/// How far the action labels follow the system text size.
///
/// The bar is pinned to the bottom of the screen and its buttons are a fixed
/// 48px tall, so a label that grew without limit would push the buttons off
/// the side of a phone (at 3x, "Chat with host" alone is wider than the
/// screen). Up to this scale the labels still grow with the user's setting;
/// beyond it the price, which can shrink to fit, takes up the slack.
const _kMaxActionLabelScale = 1.3;

class PropertyBottomBar extends StatelessWidget {
  const PropertyBottomBar({
    super.key,
    required this.property,
    required this.onCall,
    required this.onChat,
    this.onApply,
  });

  final Property property;
  final VoidCallback onCall;
  final VoidCallback onChat;

  /// Opens the apply form. When null the Apply button is not shown and the
  /// chat button keeps its full-width label, as for the listing's own host or
  /// a listing that is already taken.
  final VoidCallback? onApply;

  String _depositText() {
    final raw = property.deposit;
    if (raw == null || raw.trim().isEmpty) return '';
    final cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '');
    final numVal = num.tryParse(cleaned);
    if (numVal != null && numVal > 0) return 'Deposit: ${CountryService.priceFor(property.country, numVal)}';
    return 'Deposit: $raw';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final depositText = _depositText();
    // The price block is drawn as three fragments ("KES 60,000", " /mo", the
    // deposit line); read aloud it is one sentence.
    final priceSemantics = [
      '${CountryService.priceFor(property.country, property.price)} per month',
      if (depositText.isNotEmpty) depositText,
    ].join(', ');

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised.withValues(alpha: 0.93),
        border: const Border(top: BorderSide(color: AppColors.divider)),
        boxShadow: [BoxShadow(color: AppColors.black.withAlpha(153), blurRadius: 20, offset: const Offset(0, -6))],
      ),
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      container: true,
                      excludeSemantics: true,
                      label: priceSemantics,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  CountryService.priceFor(property.country, property.price),
                                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 20, fontWeight: FontWeight.w900, letterSpacing: -0.4),
                                ),
                                const Text(' /mo', style: TextStyle(color: AppColors.grey300, fontSize: 13, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            depositText.isNotEmpty ? depositText : 'Per month',
                            style: const TextStyle(color: AppColors.textTertiary, fontSize: 11, fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  _BounceButton(
                    onPressed: onCall,
                    semanticLabel: l10n.propertyDetailCallHost,
                    child: Container(
                      height: 48,
                      width: 48,
                      decoration: BoxDecoration(
                        color: AppColors.grey800,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(Icons.phone_outlined, color: AppColors.white, size: 20),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (onApply == null)
                    _BounceButton(
                      onPressed: onChat,
                      semanticLabel: l10n.propertyDetailChatWithHost,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.chat_bubble_outline, size: 17, color: AppColors.black),
                            const SizedBox(width: 6),
                            MediaQuery.withClampedTextScaling(
                              maxScaleFactor: _kMaxActionLabelScale,
                              child: Text(
                                l10n.propertyDetailChatWithHost,
                                style: const TextStyle(color: AppColors.black, fontWeight: FontWeight.bold, fontSize: 13.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    // Apply is the primary action, so chat shrinks to an icon.
                    _BounceButton(
                      onPressed: onChat,
                      semanticLabel: l10n.propertyDetailChatWithHost,
                      child: Container(
                        height: 48,
                        width: 48,
                        decoration: BoxDecoration(
                          color: AppColors.grey800,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(Icons.chat_bubble_outline, color: AppColors.white, size: 20),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _BounceButton(
                      onPressed: onApply!,
                      semanticLabel: l10n.applyTitle,
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: AppColors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: MediaQuery.withClampedTextScaling(
                          maxScaleFactor: _kMaxActionLabelScale,
                          child: Text(
                            l10n.applyTitle,
                            style: const TextStyle(color: AppColors.black, fontWeight: FontWeight.bold, fontSize: 13.5),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A press-and-bounce button built on a bare [GestureDetector], which exposes
/// no name and no button role to a screen reader. [semanticLabel] names it,
/// and the wrapping [Semantics] makes it an activatable button; the visual
/// child (an icon, or text that duplicates the label) is excluded so it isn't
/// read twice.
class _BounceButton extends StatefulWidget {
  const _BounceButton({required this.child, required this.onPressed, required this.semanticLabel});
  final Widget child;
  final VoidCallback onPressed;
  final String semanticLabel;

  @override
  State<_BounceButton> createState() => _BounceButtonState();
}

class _BounceButtonState extends State<_BounceButton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 100));
    _scale = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: widget.semanticLabel,
      onTap: widget.onPressed,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          _isPressed = true;
          HapticFeedback.lightImpact();
          _controller.forward();
        },
        onTapUp: (_) {
          if (!_isPressed) return;
          _isPressed = false;
          _controller.reverse();
          widget.onPressed();
        },
        onTapCancel: () {
          _isPressed = false;
          _controller.reverse();
        },
        child: ScaleTransition(
          scale: _scale,
          child: widget.child,
        ),
      ),
    );
  }
}
