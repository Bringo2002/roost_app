import 'package:flutter/material.dart';
import 'package:roost_app/theme/app_colors.dart';

/// A 3D pill with a leading 3D icon and a label, used for the quick filters
/// under the search bar (the Airbnb "All / Homes / ..." look).
///
/// The face stands [depth] above a darker edge. It sinks onto that edge while
/// held and stays sunk, with a green border and a bold label, when selected.
/// The overall size never changes, so neighbouring pills do not shift.
///
/// The selected state is announced to screen readers and the hit target is at
/// least 44 high. Motion is skipped when the system disables animations.
class QuickFilterPill extends StatefulWidget {
  const QuickFilterPill({
    super.key,
    required this.assetPath,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  /// How far a raised face stands above its edge.
  static const double depth = 4;

  /// A 3D icon image under assets/quick_filters/.
  final String assetPath;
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
                borderRadius: _radius,
                // Lit from above: a raised face is bright at the top, a sunk
                // one is shaded there.
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: selected
                      ? const [AppColors.pillFaceShade, AppColors.pillFaceLight]
                      : const [AppColors.pillFaceLight, AppColors.pillFaceShade],
                ),
                // Same width in both states so the size stays constant.
                border: Border.all(
                  color: selected ? AppColors.verified : AppColors.pillFaceLight,
                  width: 2,
                ),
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
    );
  }

  Widget _buildContent() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              widget.assetPath,
              width: 30,
              height: 30,
              filterQuality: FilterQuality.medium,
            ),
            const SizedBox(width: 10),
            Text(
              widget.label,
              style: TextStyle(
                color: widget.selected ? AppColors.black : AppColors.pillLabel,
                fontSize: 14,
                fontWeight: widget.selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
