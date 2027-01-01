import 'package:flutter/material.dart';
import 'package:roost_app/theme/app_colors.dart';

/// A soft 3D pill with a leading 3D icon and a label, used for the quick
/// filters under the search bar (the Airbnb "All / Homes / ..." look). It is
/// designed for a light surface.
///
/// Unselected, it is raised: lit along the top rim, shaded along the bottom and
/// casting a shadow. Held or selected, it is pressed into the surface, with the
/// shade inside its top edge. The size is the same in both states.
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
    final sunk = widget.selected || _held ? 1.0 : 0.0;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: sunk),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        builder: (context, value, child) => CustomPaint(
          painter: PillSurfacePainter(sunk: value),
          child: child,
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
    );
  }

  Widget _buildContent() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              widget.assetPath,
              width: 28,
              height: 28,
              filterQuality: FilterQuality.medium,
            ),
            const SizedBox(width: 8),
            Text(
              widget.label,
              style: TextStyle(
                color: AppColors.pillLabel,
                fontSize: 15,
                fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Paints a pill between raised ([sunk] 0) and pressed in ([sunk] 1). Flutter
/// has no inset shadow, so the rims are blurred bands clipped to the pill.
@visibleForTesting
class PillSurfacePainter extends CustomPainter {
  const PillSurfacePainter({required this.sunk});

  final double sunk;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final pill = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );
    final raised = 1 - sunk;

    if (raised > 0) {
      canvas.drawRRect(
        pill.shift(const Offset(0, 3)),
        Paint()
          ..color = AppColors.black.withValues(alpha: 0.22 * raised)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }

    canvas.drawRRect(
      pill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(AppColors.pillRaisedTop, AppColors.pillSunkTop, sunk)!,
            Color.lerp(
              AppColors.pillRaisedBottom,
              AppColors.pillSunkBottom,
              sunk,
            )!,
          ],
        ).createShader(rect),
    );

    // A positive offset puts the band inside the top edge, a negative one
    // inside the bottom edge.
    _rim(canvas, pill, 2, AppColors.white.withValues(alpha: raised), 0.5);
    _rim(canvas, pill, -3, AppColors.black.withValues(alpha: 0.14 * raised), 1);
    _rim(canvas, pill, 5, AppColors.black.withValues(alpha: 0.28 * sunk), 2);
    _rim(canvas, pill, -2, AppColors.white.withValues(alpha: 0.9 * sunk), 1);
  }

  void _rim(Canvas canvas, RRect pill, double offset, Color color, double blur) {
    if (color.a == 0) return;
    final band = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(pill.outerRect.inflate(20))
      ..addRRect(pill.shift(Offset(0, offset)));
    canvas
      ..save()
      ..clipRRect(pill)
      ..drawPath(
        band,
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PillSurfacePainter oldDelegate) => oldDelegate.sunk != sunk;
}
