import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/config.dart';
import 'package:roost_app/services/account_deletion_service.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/avatar_upload_helper.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/common/full_screen_image_gallery.dart';
import 'package:roost_app/pages/auth/welcome_page.dart';
import 'package:roost_app/pages/landlord/landlord_dashboard_page.dart';
import 'package:roost_app/main.dart' show userRoleNotifier;
import 'package:roost_app/widgets/profile/organisations_menu_tile.dart';
import 'package:roost_app/widgets/common/host_celebration_overlay.dart';
import 'package:roost_app/pages/landlord/landlord_verification_hub_page.dart';
import 'package:roost_app/pages/landlord/endorsement_page.dart';
import 'package:roost_app/pages/admin/admin_flagged_listings_page.dart';
import 'package:roost_app/pages/admin/admin_pending_verifications_page.dart';
import 'package:roost_app/pages/profile/saved_page.dart';
import 'package:roost_app/pages/profile/public_host_profile_page.dart';

import 'package:roost_app/models/country_config.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/services/push_notification_service.dart';
import 'package:roost_app/pages/profile/notifications_page.dart';
import 'package:roost_app/pages/profile/about_page.dart';
import 'package:roost_app/pages/profile/blocked_users_page.dart';
import 'package:roost_app/pages/profile/change_password_page.dart';
import 'package:roost_app/pages/profile/delete_account_page.dart';
import 'package:roost_app/utils/open_web_page.dart';
import 'package:roost_app/utils/server_time.dart';
import 'package:roost_app/widgets/profile/deletion_scheduled_banner.dart';
import 'package:roost_app/pages/profile/my_inspections_page.dart';
import 'package:roost_app/pages/admin/admin_identity_review_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Map<String, dynamic>? _user;
  bool _loading = true;
  String? _error;
  bool _notificationsEnabled = true;
  bool _isUploadingAvatar = false;
  bool _cancellingDeletion = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final notifEnabled =
        await PushNotificationService.isEnabled() &&
        !await PushNotificationService.isBlocked();
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _notificationsEnabled = notifEnabled;
    });
    try {
      final data = await ApiService.get('/api/users/me');
      if (!mounted) return;
      setState(() {
        _user = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  /// Shows a bottom sheet to choose Camera, Gallery, or Remove Photo,
  /// then executes the upload or removal flow.
  Future<void> _onEditAvatarTapped() async {
    final currentAvatar = _user?['avatarUrl']?.toString();
    final hasAvatar = currentAvatar != null && currentAvatar.isNotEmpty;

    final String? action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surfaceRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.grey700,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Text(
                'Change Profile Photo',
                style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded, color: AppColors.white),
                title: const Text('Take a photo', style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded, color: AppColors.white),
                title: const Text('Choose from gallery', style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (hasAvatar) ...[
                const Divider(color: AppColors.divider),
                ListTile(
                  leading: const Icon(Icons.fullscreen_rounded, color: AppColors.white),
                  title: const Text('View full screen photo', style: TextStyle(color: Colors.white)),
                  onTap: () => Navigator.pop(ctx, 'view'),
                ),
                ListTile(
                  // Destructive action styled the same grey/white way
                  // as everywhere else in the app (e.g.
                  // RoostSheetSubmitButton.isDestructive) rather than
                  // red, which doesn't appear anywhere else in Roost's
                  // action styling.
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.grey400),
                  title: const Text('Remove profile photo', style: TextStyle(color: AppColors.grey400)),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
              ],
            ],
          ),
        ),
      ),
    );

    if (action == null || !mounted) return;

    if (action == 'view') {
      if (currentAvatar != null && currentAvatar.isNotEmpty) {
        FullScreenImageGallery.open(context, [currentAvatar]);
      }
      return;
    }

    setState(() => _isUploadingAvatar = true);
    try {
      if (action == 'remove') {
        await AvatarUploadHelper.removeAvatar();
        await _loadProfile();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile picture removed.')),
          );
        }
      } else {
        final source = action == 'camera' ? ImageSource.camera : ImageSource.gallery;
        await AvatarUploadHelper.pickUploadAndSave(source);
        await _loadProfile();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile picture updated!')),
          );
        }
      }
    } on AvatarSaveException catch (e) {
      // The photo already made it to the CDN -- offer to retry just
      // the save step (reusing e.uploadedUrl) instead of forcing a
      // full re-upload, which would leave a second orphaned file
      // behind on a second failure.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _retrySaveAvatar(e.uploadedUrl),
            ),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toUserMessage('Failed to update profile picture.'))),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _retrySaveAvatar(String uploadedUrl) async {
    setState(() => _isUploadingAvatar = true);
    try {
      await AvatarUploadHelper.saveToProfile(uploadedUrl);
      await _loadProfile();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile picture updated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toUserMessage('Still could not save your photo.')),
            action: SnackBarAction(label: 'Retry', onPressed: () => _retrySaveAvatar(uploadedUrl)),
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  /// Opens the delete-account screen. It pops with `true` once the user has
  /// scheduled the deletion and tapped Done, which signs them out. Any other
  /// way back reloads the profile so the scheduled-deletion banner shows.
  Future<void> _openDeleteAccount() async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DeleteAccountPage(
          email: _user?['email']?.toString() ?? '',
          // Use the explicit hasPassword flag from the backend. Falls back
          // to true (ask for password) when the flag is absent, which is
          // the safer default.
          requiresPassword: _user?['hasPassword'] == true,
        ),
      ),
    );
    if (!mounted) return;
    if (deleted == true) {
      _logout();
    } else {
      _loadProfile();
    }
  }

  Future<void> _cancelDeletion() async {
    // Confirmation dialog to prevent accidental cancellations
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Keep your account?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Your scheduled deletion will be cancelled and your '
          'listings will remain active.',
          style: TextStyle(color: Colors.grey, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Go Back', style: TextStyle(color: Colors.white)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keep Account', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _cancellingDeletion = true);
    try {
      await AccountDeletionService.cancel();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account deletion cancelled')),
      );
      await _loadProfile();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Something went wrong. Please try again.')),
      );
    } finally {
      if (mounted) setState(() => _cancellingDeletion = false);
    }
  }

  /// The privacy policy lives on the website so there is one copy to keep
  /// accurate. Opens it in an in-app browser tab and says so if it cannot.
  Future<void> _openPrivacyPolicy() async {
    final opened = await openWebPage(Uri.parse(AppConfig.privacyPolicyUrl));
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the privacy policy. Please try again.')),
      );
    }
  }

  void _logout() async {
    await AuthService.logout();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const WelcomePage()),
        (route) => false,
      );
    }
  }

  Future<void> _becomeLandlord() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ApiService.post('/api/auth/lister-profile');
      await _loadProfile();
      if (!mounted) return;
      // Tell the bottom-nav shell that the user is now a LANDLORD so the
      // "+" create-listing button appears immediately.
      userRoleNotifier.value = 'LANDLORD';
      // Show premium celebration overlay instead of a plain SnackBar.
      final userName = _user?['name']?.toString() ?? 'Host';
      if (!mounted) return;
      HostCelebrationOverlay.show(
        context,
        userName: userName,
        onContinue: () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const LandlordDashboardPage()));
        },
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Could not enable hosting: $e')),
      );
    }
  }

  void _openPublicProfile() {
    final name = _user?['name'] ?? 'Landlord Host';
    final email = _user?['email'] ?? '';
    final phone = _user?['phone'] ?? '+254 712 345 678';
    final role = _user?['role'] ?? 'LANDLORD';
    final id = _user?['_id'] ?? _user?['id'] ?? 'user_123';
    final avatarUrl = _user?['avatarUrl']?.toString();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicHostProfilePage(
          hostId: id.toString(),
          hostName: name.toString(),
          hostEmail: email.toString(),
          hostPhone: phone.toString(),
          hostRole: role.toString(),
          hostAvatarUrl: avatarUrl,
          isTitleDeedVerified: true,
          isPhoneVerified: true,
          isOwnerEndorsed: true,
          showSafetyActions: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator(color: Colors.white)),
      );
    }

    if (_error != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Failed to load profile', style: TextStyle(color: AppColors.grey400, fontSize: 16)),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadProfile,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final name = _user?['name'] ?? 'User';
    final email = _user?['email'] ?? '';
    final phone = _user?['phone'] ?? '+254 712 345 678';
    final role = _user?['role'] ?? 'TENANT';
    final isLandlord = role.toString().toUpperCase() == 'LANDLORD';
    final isAdmin = role.toString().toUpperCase() == 'ADMIN';
    final avatarUrl = _user?['avatarUrl']?.toString();
    final deletionScheduledAt = parseServerDateTime(_user?['deletionScheduledAt']?.toString());
    final initials = name.isNotEmpty
        ? name.split(' ').map((w) => w.isNotEmpty ? w[0] : '').take(2).join().toUpperCase()
        : 'R';

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          'Profile',
          style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
        ),
        actions: [
          ValueListenableBuilder<int>(
            valueListenable: PushNotificationService.unreadCountNotifier,
            builder: (context, unreadCount, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined, color: Colors.white, size: 24),
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsPage()));
                    },
                  ),
                  if (unreadCount > 0)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: AppColors.white,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '$unreadCount',
                          style: const TextStyle(color: AppColors.black, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Top Hero Banner ("Become a Host" / "Verified Host Status") ──
                _buildHeroCard(isLandlord),

                const SizedBox(height: 20),

                // ── User Header Card ──────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      _buildAvatarWidget(avatarUrl, initials),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              phone,
                              style: TextStyle(color: AppColors.grey400, fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              email,
                              style: TextStyle(color: AppColors.textTertiary, fontSize: 12),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                if (deletionScheduledAt != null) ...[
                  DeletionScheduledBanner(
                    scheduledAt: deletionScheduledAt,
                    cancelling: _cancellingDeletion,
                    onCancel: _cancelDeletion,
                  ),
                  const SizedBox(height: 24),
                ],

                // ── Group 1: Account & Public Profile ───────────────────────
                const Text(
                  'ACCOUNT SETTINGS',
                  style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline_rounded, color: Colors.white),
                        title: const Text('View Public Profile', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        subtitle: Text(
                          isLandlord ? 'Preview how tenants view your trust badges & listings' : 'Preview your user profile',
                          style: TextStyle(color: AppColors.textTertiary, fontSize: 12),
                        ),
                        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                        onTap: _openPublicProfile,
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        leading: const Icon(Icons.favorite_border_rounded, color: Colors.white),
                        title: const Text('Saved Properties', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const SavedPage()));
                        },
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        leading: const Icon(Icons.assignment_outlined, color: Colors.white),
                        title: const Text('My Inspections', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        subtitle: const Text('Move-in condition reports & deposit protection', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const MyInspectionsPage()),
                          );
                        },
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        leading: const Icon(Icons.lock_outline_rounded, color: Colors.white),
                        title: const Text('Change Password', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const ChangePasswordPage()));
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ── Group 2: Hosting & Verification ──────────────────────────
                const Text(
                  'HOSTING & VERIFICATION',
                  style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: [
                      // Leads the group and draws its own divider underneath.
                      const OrganisationsMenuTile(),
                      if (isLandlord) ...[
                        ListTile(
                          leading: const Icon(Icons.shield_outlined, color: AppColors.white),
                          title: const Text('Landlord Verification Center', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                          subtitle: const Text('Upload title deeds & AI verification', style: TextStyle(color: Colors.grey, fontSize: 12)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const LandlordVerificationHubPage()));
                          },
                        ),
                        const Divider(height: 1, color: AppColors.divider),
                        ListTile(
                          leading: const Icon(Icons.holiday_village_outlined, color: Colors.white),
                          title: const Text('My Listed Properties', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const LandlordDashboardPage()));
                          },
                        ),
                        const Divider(height: 1, color: AppColors.divider),
                        ListTile(
                          leading: const Icon(Icons.link_rounded, color: Colors.white),
                          title: const Text('Endorse a Caretaker / Agent', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const EndorsementPage()));
                          },
                        ),
                      ] else ...[
                        ListTile(
                          leading: const Icon(Icons.add_home_work_outlined, color: AppColors.white),
                          title: const Text('Become a Host / List Property', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                          subtitle: const Text('Enable hosting mode to list properties on Roost', style: TextStyle(color: Colors.grey, fontSize: 12)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: _becomeLandlord,
                        ),
                      ],

                      if (isAdmin) ...[
                        const Divider(height: 1, color: AppColors.divider),
                        ListTile(
                          leading: const Icon(Icons.verified_outlined, color: AppColors.white),
                          title: const Text('Pending Admin Verifications', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminPendingVerificationsPage()));
                          },
                        ),
                        const Divider(height: 1, color: AppColors.divider),
                        ListTile(
                          leading: const Icon(Icons.badge_outlined, color: AppColors.white),
                          title: const Text('Identity Verifications', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminIdentityReviewPage()));
                          },
                        ),
                        const Divider(height: 1, color: AppColors.divider),
                        ListTile(
                          leading: const Icon(Icons.flag_outlined, color: AppColors.grey400),
                          title: const Text('Flagged Listings Audit', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminFlaggedListingsPage()));
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ── Group 3: Preferences & System Settings ───────────────────
                const Text(
                  'PREFERENCES & REGION',
                  style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile(
                        secondary: const Icon(Icons.notifications_outlined, color: Colors.white),
                        title: const Text('Push Notifications', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        value: _notificationsEnabled,
                        activeThumbColor: Colors.white,
                        onChanged: (val) async {
                          final messenger = ScaffoldMessenger.of(context);
                          final blocked = AppLocalizations.of(context)!.notificationsBlocked;
                          setState(() => _notificationsEnabled = val);
                          final on = await PushNotificationService.setEnabled(val);
                          if (mounted) setState(() => _notificationsEnabled = on);
                          messenger.hideCurrentSnackBar();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(val
                                  ? (on ? 'Push notifications enabled' : blocked)
                                  : 'Push notifications disabled'),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        },
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        leading: const Icon(Icons.language_outlined, color: Colors.white),
                        title: const Text('Country / Region', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${CountryService.config.flag} ${CountryService.config.code}',
                              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.chevron_right, color: Colors.grey),
                          ],
                        ),
                        onTap: () => _showCountryPickerBottomSheet(context),
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        leading: const Icon(Icons.location_on_outlined, color: Colors.white),
                        title: const Text('Location Access', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        trailing: Text('Enabled', style: TextStyle(color: AppColors.grey400, fontSize: 13, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ── Group 4: Support & Legal ─────────────────────────────────
                const Text(
                  'SUPPORT & LEGAL',
                  style: TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1),
                ),
                const SizedBox(height: 8),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.block_outlined, color: Colors.white),
                        title: const Text('Blocked users', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const BlockedUsersPage()));
                        },
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        leading: const Icon(Icons.privacy_tip_outlined, color: Colors.white),
                        title: const Text('Privacy Policy', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                        onTap: _openPrivacyPolicy,
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        leading: const Icon(Icons.info_outline, color: Colors.white),
                        title: const Text('About Roost', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                        subtitle: Text('v1.0.2 · ${CountryService.config.name}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                        trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                        onTap: () {
                          Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutRoostPage()));
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // Sign Out Button
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: TextButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout, color: AppColors.grey400, size: 20),
                    label: const Text(
                      'Log Out',
                      style: TextStyle(color: AppColors.grey400, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),

                // Last-in-page entry point in the destructive red, so it is easy to find but hard to hit by accident.
                // While a deletion is scheduled the banner above offers Cancel instead.
                if (deletionScheduledAt == null)
                  Center(
                    child: TextButton(
                      onPressed: _openDeleteAccount,
                      child: const Text(
                        'Delete Account',
                        style: TextStyle(color: AppColors.destructive, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),

                const SizedBox(height: 110), // Padding for floating switcher pill
              ],
            ),
          ),

          // ── Airbnb-Style Floating Mode Switcher Pill (`⇄ Switch to Hosting`) ──
          Positioned(
            left: 0,
            right: 0,
            bottom: 24 + MediaQuery.paddingOf(context).bottom,
            child: Center(
              child: GestureDetector(
                onTap: () {
                  if (isLandlord) {
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const LandlordDashboardPage()));
                  } else {
                    _becomeLandlord();
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 16,
                        spreadRadius: 2,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.swap_horiz_rounded, color: Colors.black, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        isLandlord ? 'Switch to Hosting Dashboard' : 'Switch to Hosting',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Tappable avatar circle that shows the user's profile photo or their
  /// initials if no photo has been uploaded yet.
  ///
  /// While an upload is in-flight [_isUploadingAvatar] replaces the content
  /// with a [CircularProgressIndicator] so the user gets instant feedback.
  Widget _buildAvatarWidget(String? avatarUrl, String initials) {
    final userName = _user?['name'] ?? 'User';
    return Semantics(
      label: 'Profile picture of $userName',
      hint: 'Double tap to change profile picture',
      button: true,
      child: GestureDetector(
        onTap: _isUploadingAvatar ? null : _onEditAvatarTapped,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.grey800,
                border: Border.all(color: AppColors.grey600, width: 2),
              ),
              child: ClipOval(
                child: _isUploadingAvatar
                    ? const Center(
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.white,
                          ),
                        ),
                      )
                    : (avatarUrl != null && avatarUrl.isNotEmpty)
                        ? CachedNetworkImage(
                            imageUrl: avatarUrl,
                            fit: BoxFit.cover,
                            width: 68,
                            height: 68,
                            placeholder: (context, url) => const Center(
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                            errorWidget: (context, url, error) => Center(
                              child: Text(
                                initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          )
                        : Center(
                            child: Text(
                              initials,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
              ),
            ),
            // Camera badge overlay
            Positioned(
              bottom: 0,
              right: -2,
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.black, width: 1.5),
                ),
                child: const Icon(Icons.camera_alt_rounded, color: Colors.black, size: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroCard(bool isLandlord) {

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        // A single monochrome gradient regardless of role -- role is
        // already conveyed by the badge/label inside this card, so a
        // differently-colored background per role added a visual
        // distinction that carried no extra information.
        gradient: const LinearGradient(
          colors: [AppColors.black, AppColors.grey900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.white.withValues(alpha: 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isLandlord ? Icons.home_work_rounded : Icons.add_home_rounded,
                  color: Colors.white,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLandlord ? 'Host Mode Active ✓' : 'Become a Host',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isLandlord
                          ? 'Manage your properties, tenant inquiries & AI verifications.'
                          : "It's easy to start listing rentals and connect with verified tenants.",
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 13,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () {
              if (isLandlord) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const LandlordDashboardPage()));
              } else {
                _becomeLandlord();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(
              isLandlord ? 'Go to Host Dashboard' : 'List Property',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  void _showCountryPickerBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceRaised,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Select Country / Region',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...CountryConfig.all.map((c) {
                  final isSelected = CountryService.config.code == c.code;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    leading: Text(c.flag, style: const TextStyle(fontSize: 28)),
                    title: Text(c.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    subtitle: Text('${c.currencyCode} (${c.currencySymbol})', style: const TextStyle(color: Colors.grey, fontSize: 12)),
                    trailing: isSelected ? const Icon(Icons.check_circle, color: Colors.white) : null,
                    onTap: () async {
                      await CountryService.instance.setCountry(c);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!mounted) return;
                      setState(() {});
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }
}
