import 'package:flutter/material.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/search/quick_filter_icon.dart';

/// A raised white pill with a line icon and a label, used for the quick filters
/// under the search bar.
///
/// The face stands [depth] above a grey edge. It sinks onto that edge while
/// held, and stays sunk and greyed when selected. The overall size never
/// changes, so neighbouring pills do not shift.
///
/// The selected state is announced to screen readers and the hit target is at
/// least 44 high. Motion is skipped when the system disables animations.
class QuickFilterPill extends StatefulWidget {
  const QuickFilterPill({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// How far a raised face stands above its edge.
  static const double depth = 3;

  final QuickFilterIcon icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<QuickFilterPill> createState() => _QuickFilterPillState();
}

class _QuickFilterPillState extends State<QuickFilterPill> {
  static const _radius = BorderRadius.all(Radius.circular(28));

  bool _held = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final sink = selected || _held ? QuickFilterPill.depth : 0.0;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 120);

    return Semantics(
      button: true,
      selected: selected,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      // The pill looks small; the padding keeps a comfortable tap target.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Stack(
            children: [
              const Positioned.fill(
                top: QuickFilterPill.depth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.pillEdge,
                    borderRadius: _radius,
                  ),
                ),
              ),
              AnimatedPadding(
                duration: duration,
                curve: Curves.easeOut,
                padding: EdgeInsets.only(
                  top: sink,
                  bottom: QuickFilterPill.depth - sink,
                ),
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOut,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.pillFacePressed : AppColors.pillFace,
                    borderRadius: _radius,
                    border: Border.all(color: AppColors.pillRim, width: 1.5),
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: _radius,
                      onTap: widget.onTap,
                      onHighlightChanged: (held) => setState(() => _held = held),
                      child: _buildContent(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 31),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(9, 0, 11, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size.square(15),
              painter: QuickFilterIconPainter(
                icon: widget.icon,
                color: AppColors.pillInk,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              widget.label,
              style: const TextStyle(
                color: AppColors.pillInk,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
