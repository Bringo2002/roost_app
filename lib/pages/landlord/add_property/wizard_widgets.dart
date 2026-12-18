// Presentational widgets used by the wizard's steps. Part of the wizard
// library (see add_property_page.dart) so they stay private to it.

part of '../add_property_page.dart';

/// Selectable role chip used in the management role picker.
class _RoleChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RoleChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.indigo.withValues(alpha: 0.15)
                : AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  selected ? AppColors.indigo : AppColors.borderDeep,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              Icon(icon,
                  color: selected ? AppColors.indigo : Colors.grey[500],
                  size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.grey[500],
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A label + switch toggle row.
class _ToggleRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _ToggleRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.grey[400], fontSize: 13)),
        Switch.adaptive(
          value: value,
          onChanged: onChanged,
          activeTrackColor: AppColors.indigo,
        ),
      ],
    );
  }
}

/// Step heading: numbered badge + title + subtitle.
class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
  });

  final int stepNumber;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(color: Colors.grey[500], fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

/// Tap-to-upload icon tile used in Photos step.
class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.surfaceContainerHighest),
        ),
        child: Column(
          children: [
            Icon(icon, color: Colors.white70, size: 26),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }
}

/// Stepper widget for integer values (beds, baths).
class _StepperField extends StatelessWidget {
  const _StepperField({
    required this.label,
    required this.value,
    required this.min,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: TextStyle(
                  color: Colors.grey[500],
                  fontSize: 11,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              GestureDetector(
                onTap: value > min ? () => onChanged(value - 1) : null,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: value > min
                        ? Colors.white.withValues(alpha: 0.1)
                        : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: value > min
                          ? AppColors.surfaceContainerHighest
                          : Colors.white12,
                    ),
                  ),
                  child: Icon(Icons.remove,
                      size: 16,
                      color: value > min ? Colors.white : Colors.white24),
                ),
              ),
              Text('$value',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              GestureDetector(
                onTap: () => onChanged(value + 1),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.surfaceContainerHighest),
                  ),
                  child: const Icon(Icons.add, size: 16, color: Colors.white),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// GPS prompt card shown before location is captured.
class _GpsPromptCard extends StatelessWidget {
  const _GpsPromptCard({
    required this.hasError,
    required this.isChecking,
    required this.onTap,
  });

  final bool hasError;
  final bool isChecking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasError
              ? AppColors.destructive.withValues(alpha: 0.6)
              : AppColors.warning.withValues(alpha: 0.4),
          width: 1.3,
        ),
      ),
      child: Column(
        children: [
          // Animated ping icon
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.9, end: 1.1),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOut,
            builder: (_, v, child) => Transform.scale(scale: v, child: child),
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.warning.withValues(alpha: 0.12),
              ),
              child:
                  const Icon(Icons.my_location, color: AppColors.warning, size: 28),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "Confirm your GPS location",
            textAlign: TextAlign.center,
            style: TextStyle(
                color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            "Stand at the property and tap below.\nThis is what earns the Verified badge.",
            textAlign: TextAlign.center,
            style:
                TextStyle(color: Colors.grey[500], fontSize: 12.5, height: 1.4),
          ),
          if (hasError) ...[
            const SizedBox(height: 8),
            const Text('Required to continue',
                style: TextStyle(
                    color: AppColors.destructive,
                    fontSize: 12,
                    fontWeight: FontWeight.w600)),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: isChecking ? null : onTap,
              icon: isChecking
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.black54))
                  : const Icon(Icons.my_location, size: 16),
              label: Text(
                  isChecking ? 'Getting location…' : 'Use My Current Location'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// GPS confirmed card (green glow, lat/lng, update link).
class _GpsConfirmedCard extends StatelessWidget {
  const _GpsConfirmedCard({
    required this.latitude,
    required this.longitude,
    required this.verified,
    required this.isChecking,
    required this.onUpdate,
  });

  final double latitude;
  final double longitude;
  final bool verified;
  final bool isChecking;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    final color = verified ? AppColors.landlordAccent : Colors.white54;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1.3),
        boxShadow: verified
            ? [
                BoxShadow(
                    color: color.withValues(alpha: 0.15),
                    blurRadius: 16,
                    spreadRadius: 1)
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(
              verified ? Icons.verified_rounded : Icons.location_on_rounded,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                verified
                    ? "You're at this location — confirmed"
                    : 'Location captured',
                style: TextStyle(
                    color: color, fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}',
            style: TextStyle(color: Colors.grey[500], fontSize: 12),
          ),
          if (verified) ...[
            const SizedBox(height: 3),
            Text('This counts toward your Verified badge',
                style: TextStyle(
                    color: color.withValues(alpha: 0.8), fontSize: 12)),
          ],
          const SizedBox(height: 12),
          GestureDetector(
            onTap: isChecking ? null : onUpdate,
            child: Text(
              isChecking ? 'Updating…' : 'Update location',
              style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 12,
                  decoration: TextDecoration.underline),
            ),
          ),
        ],
      ),
    );
  }
}

/// Review step row with icon, title, value, and inline edit link.
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.isOk,
    required this.onEdit,
    this.badge,
    this.badgeColor,
  });

  final IconData icon;
  final String title;
  final String value;
  final bool isOk;
  final VoidCallback onEdit;
  final String? badge;
  final Color? badgeColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceContainerHigh),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: isOk ? Colors.white60 : AppColors.destructive),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text(value,
                    style: TextStyle(
                        color: Colors.grey[400], fontSize: 12.5, height: 1.4)),
                if (badge != null) ...[
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.verified_rounded,
                        size: 12, color: badgeColor ?? Colors.white54),
                    const SizedBox(width: 4),
                    Text(badge!,
                        style: TextStyle(
                            color: badgeColor ?? Colors.white54,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ]),
                ],
              ],
            ),
          ),
          GestureDetector(
            onTap: onEdit,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(6),
              ),
              child: const Text('Edit',
                  style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      fontWeight: FontWeight.w500)),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Success dialog ─────────────────────────────────────────────────────────
