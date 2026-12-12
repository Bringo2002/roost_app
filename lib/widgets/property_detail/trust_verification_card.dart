import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/l10n/property_labels.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/common/full_screen_image_gallery.dart';
import 'package:roost_app/widgets/property_detail/roost_bottom_sheet.dart';
import 'package:roost_app/pages/profile/public_host_profile_page.dart';

/// The "Hosted by" card: avatar, name, management-role badge (Direct
/// Owner / Caretaker Managed / Authorized Agent, with an "Endorsed"
/// variant), and a 3-item verification checkpoints grid (phone / GPS /
/// document proof).
///
/// Monochrome redesign of the previous version, which used a green glow
/// + border for verified listings and a purple tint for caretaker/agent
/// roles -- both accent colors, against the app's own declared
/// black/white/grey brand rule. Verified status is now expressed the
/// same way [VerificationBadges] does it: solid white fill vs. a
/// subdued outline, not a color swap.
class TrustVerificationCard extends StatelessWidget {
  const TrustVerificationCard({super.key, required this.property});

  final Property property;

  String _name(AppLocalizations l10n) =>
      property.landlordName ?? (property.owner?.name ?? l10n.propertyDetailHostFallbackName);

  /// Formats the response-time label defensively.
  ///
  /// The backend may send the raw duration (e.g. `"15 min"`) or a
  /// pre-formatted string (e.g. `"Usually responds within 15 min"`).
  /// Without this guard, the old code would produce the doubled text
  /// "Usually responds within Usually responds within 15 min".
  ///
  /// The duration itself is backend text and is shown as received; only the
  /// sentence around it is localized. A backend-supplied "Usually ..."
  /// sentence is passed through untouched.
  String _responseTimeLabel(AppLocalizations l10n) {
    final raw = property.owner?.responseTime;
    if (raw == null || raw.isEmpty) return l10n.propertyDetailResponseTimeUnavailable;
    if (raw.toLowerCase().startsWith('usually')) return raw;
    return l10n.propertyDetailResponseTimeUsually(raw);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = _name(l10n);
    final avatarUrl = property.owner?.avatarUrl;
    final gpsOk = property.gpsVerified || property.verified;
    final docOk = property.documentVerified || property.hasSubmittedDocuments || property.verified;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: property.verified ? AppColors.white : AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PublicHostProfilePage(
                    hostId: property.landlordId?.toString() ?? '',
                    hostName: name,
                    hostPhone: property.landlordPhone,
                    hostRole: 'LANDLORD',
                    hostAvatarUrl: property.owner?.avatarUrl,
                    isTitleDeedVerified: property.documentVerified || property.verified,
                    isPhoneVerified: true,
                    isOwnerEndorsed: property.landlordEndorsed,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  // ── Avatar — tappable to view full-screen when a photo exists ──
                  _HostAvatar(
                    name: name,
                    avatarUrl: avatarUrl,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            if (property.verified) ...[
                              const SizedBox(width: 4),
                              const Icon(Icons.verified, color: AppColors.white, size: 16),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        _ManagementRoleBadge(property: property),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.bolt, color: AppColors.grey500, size: 14),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _responseTimeLabel(l10n),
                                style: const TextStyle(color: AppColors.textTertiary, fontSize: 12),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.grey400, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 14),

          Text(l10n.propertyDetailTrustHeading, style: TextStyle(color: AppColors.grey400, fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _TrustCheckpointPill(icon: Icons.phone_android_rounded, title: l10n.propertyDetailTrustPhone, isVerified: true, onTap: () => showDetails(context, property))),
              const SizedBox(width: 8),
              Expanded(child: _TrustCheckpointPill(icon: Icons.my_location_rounded, title: l10n.propertyDetailTrustGps, isVerified: gpsOk, onTap: () => showDetails(context, property))),
              const SizedBox(width: 8),
              Expanded(child: _TrustCheckpointPill(icon: Icons.description_outlined, title: l10n.propertyDetailTrustDoc, isVerified: docOk, onTap: () => showDetails(context, property))),
            ],
          ),

          if (property.verified) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: AppColors.white, borderRadius: BorderRadius.circular(10)),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_rounded, color: AppColors.black, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.propertyDetailTrustVerifiedBanner,
                      style: const TextStyle(color: AppColors.black, fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Shows the full breakdown behind the checkpoints grid above. Static
  /// so it can be triggered from the verification badges row too,
  /// without those badges needing to hold a reference to this widget.
  static void showDetails(BuildContext context, Property property) {
    final l10n = AppLocalizations.of(context)!;
    final gpsOk = property.gpsVerified || property.verified;
    final docOk = property.documentVerified || property.hasSubmittedDocuments || property.verified;

    RoostBottomSheet.show(
      context: context,
      title: l10n.propertyDetailTrustSheetTitle,
      subtitle: l10n.propertyDetailTrustSheetSubtitle,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ProofModalRow(
            icon: Icons.phone_android_rounded,
            title: l10n.propertyDetailTrustPhoneTitle,
            subtitle: l10n.propertyDetailTrustPhoneBody,
            isVerified: true,
          ),
          const SizedBox(height: 14),
          _ProofModalRow(
            icon: Icons.my_location_rounded,
            title: l10n.propertyDetailTrustGpsTitle,
            subtitle: l10n.propertyDetailTrustGpsBody,
            isVerified: gpsOk,
          ),
          const SizedBox(height: 14),
          _ProofModalRow(
            icon: Icons.description_outlined,
            title: l10n.propertyDetailTrustDocTitle,
            subtitle: l10n.propertyDetailTrustDocBody,
            isVerified: docOk,
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: Text(l10n.propertyDetailTrustGotIt, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Host avatar (extracted from 3x-duplicated inline code)
// ──────────────────────────────────────────────────────────────────────────────

/// Circular avatar with letter-initial fallback, expand-hint badge when a
/// real photo exists, and full-screen tap-to-view. Replaces three identical
/// copy-pasted avatar containers that were inline in [TrustVerificationCard].
class _HostAvatar extends StatelessWidget {
  const _HostAvatar({required this.name, required this.avatarUrl});

  final String name;
  final String? avatarUrl;

  static const _size = 48.0;

  String get _initial => name.isNotEmpty ? name[0].toUpperCase() : 'L';

  bool get _hasPhoto => avatarUrl != null && avatarUrl!.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _hasPhoto
          ? () => FullScreenImageGallery.open(context, [avatarUrl!])
          : null,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.grey700, width: 1.5),
            ),
            child: ClipOval(child: _buildImage()),
          ),
          if (_hasPhoto)
            Positioned(
              bottom: -2,
              right: -2,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.grey800,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.grey600, width: 0.8),
                ),
                child: const Icon(
                  Icons.open_in_full_rounded,
                  color: AppColors.white,
                  size: 9,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImage() {
    if (!_hasPhoto) return _letterFallback();
    return CachedNetworkImage(
      imageUrl: avatarUrl!,
      width: _size,
      height: _size,
      fit: BoxFit.cover,
      // Width only: setting both makes Flutter decode to an exact square and
      // squeezes any photo that isn't one. The height follows the photo's
      // own ratio and BoxFit.cover crops it. 3x covers dense phone screens.
      memCacheWidth: (_size * 3).toInt(),
      placeholder: (_, __) => _letterFallback(),
      errorWidget: (_, __, ___) => _letterFallback(),
    );
  }

  Widget _letterFallback() {
    return Container(
      width: _size,
      height: _size,
      color: AppColors.white,
      child: Center(
        child: Text(
          _initial,
          style: const TextStyle(
            color: AppColors.black,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
    );
  }
}

class _ManagementRoleBadge extends StatelessWidget {
  const _ManagementRoleBadge({required this.property});

  final Property property;

  @override
  Widget build(BuildContext context) {
    // Endorsed roles (landlord-vouched-for caretaker/agent) stand out
    // with a solid fill; every other role gets the subdued outline --
    // same solid-vs-outline hierarchy used throughout, no accent hue.
    final endorsed = !property.isDirectLandlord && property.landlordEndorsed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: endorsed ? AppColors.white : AppColors.grey800,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        property.managementRoleLabel(AppLocalizations.of(context)!),
        style: TextStyle(
          color: endorsed ? AppColors.black : AppColors.grey400,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// The verified / pending state of a checkpoint is drawn only as an icon, so
/// it is spelled out in the semantics label ("GPS Location, Verified").
class _TrustCheckpointPill extends StatelessWidget {
  const _TrustCheckpointPill({required this.icon, required this.title, required this.isVerified, required this.onTap});

  final IconData icon;
  final String title;
  final bool isVerified;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final status = isVerified ? l10n.propertyDetailStatusVerified : l10n.propertyDetailStatusPending;
    return Semantics(
      container: true,
      button: true,
      excludeSemantics: true,
      label: '$title, $status',
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: isVerified ? AppColors.grey800 : AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isVerified ? AppColors.grey600 : AppColors.divider),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isVerified ? Icons.check_circle_rounded : Icons.pending_outlined,
                color: isVerified ? AppColors.white : AppColors.grey500,
                size: 13,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  title,
                  style: TextStyle(
                    color: isVerified ? AppColors.white : AppColors.grey400,
                    fontSize: 11,
                    fontWeight: isVerified ? FontWeight.bold : FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProofModalRow extends StatelessWidget {
  const _ProofModalRow({required this.icon, required this.title, required this.subtitle, required this.isVerified});

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isVerified;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final status = isVerified ? l10n.propertyDetailStatusVerified : l10n.propertyDetailStatusPending;
    // One reading per row ("Phone Authenticated, Verified. Landlord phone ..."),
    // with the state spelled out because the row only draws it as an icon.
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: '$title, $status. $subtitle',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: isVerified ? AppColors.grey800 : AppColors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: isVerified ? AppColors.white : AppColors.grey500, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(title, style: const TextStyle(color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(width: 6),
                    Icon(
                      isVerified ? Icons.check_circle_rounded : Icons.pending_outlined,
                      color: isVerified ? AppColors.white : AppColors.grey500,
                      size: 14,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(color: AppColors.grey400, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
