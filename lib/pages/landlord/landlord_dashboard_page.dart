import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:shimmer/shimmer.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/models/gps_verification.dart';
import 'package:roost_app/models/my_listings_page.dart';
import 'package:roost_app/models/publication_violation.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/services/location_service.dart';
import 'package:roost_app/pages/landlord/add_property_page.dart';
import 'package:roost_app/pages/landlord/landlord_verification_hub_page.dart';
import 'package:roost_app/pages/landlord/endorsement_page.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/theme/app_text_styles.dart';
import 'package:roost_app/utils/landlord_listing_organizer.dart';
import 'package:roost_app/utils/publication_errors.dart';
import 'package:roost_app/utils/user_message.dart';
import 'package:roost_app/widgets/landlord/landlord_property_card.dart';
import 'package:url_launcher/url_launcher.dart';

/// The shared [userMessage], tagged so the dashboard's log lines are
/// traceable.
String _userMessage(Object error, String fallback) =>
    userMessage(error, fallback, source: 'LandlordDashboard');

class LandlordDashboardPage extends StatefulWidget {
  const LandlordDashboardPage({super.key});

  @override
  State<LandlordDashboardPage> createState() => _LandlordDashboardPageState();
}

class _LandlordDashboardPageState extends State<LandlordDashboardPage> {
  static const int _pageSize = 20;
  // How close to the bottom (in logical pixels) triggers loading the next
  // page, so new rows are ready before the user actually hits the end.
  static const double _loadMoreThreshold = 400;

  /// Items for the CURRENTLY SELECTED filter only -- GET /api/v2/properties/
  /// my-listings filters and sorts server-side now, so this is already in
  /// display order and never needs client-side filtering. Switching filters
  /// clears this and starts over at page 0 (see [_selectFilter]).
  List<Property> _myListings = [];
  bool _loading = true;
  bool _loadingMore = false;
  int _nextPage = 0;
  bool _hasNext = true;
  String _selectedFilter = 'ALL';

  /// Whole-portfolio counts from the server (every status/filter bucket,
  /// regardless of `_selectedFilter` or how many pages are loaded) --
  /// `_myListings` only ever holds the pages scrolled through for the
  /// current filter, so the stats header and chip badges can no longer be
  /// computed from it the way they could before pagination.
  int _totalCount = 0;
  int _draftsCount = 0;
  int _availableCount = 0;
  int _rentedCount = 0;
  int _verifiedCount = 0;

  /// Set only when the first page of a load/refresh fails. Cleared on the
  /// next attempt. Rendered as a full retry state only when we have
  /// nothing else to show (`_myListings` is empty) -- a load-more failure
  /// with existing rows on screen just surfaces the snackbar below and
  /// keeps showing what's already loaded.
  String? _loadError;

  /// Ids of listings with an action (edit, publish, verify-gps, delete,
  /// toggle-availability) currently in flight. Guards every per-listing
  /// action below so a slow round trip can't be fired twice from a
  /// double-tap, and lets the UI show a spinner instead of sitting
  /// silently unresponsive while the request is out.
  final Set<int> _busyIds = {};

  bool _isBusy(Property property) =>
      property.id != null && _busyIds.contains(property.id);

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadListings();
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loading || _loadingMore || !_hasNext) return;
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= _loadMoreThreshold) {
      _loadMore();
    }
  }

  /// Draft listings first, published/rented after -- stable within each
  /// group. Re-run after any local mutation that can change `status`
  /// (currently just publish) so the loaded rows don't wait for a reload
  /// to reflect the new grouping. See LandlordListingOrganizer for the
  /// (separately unit-tested) rule itself.
  void _sortListings() {
    LandlordListingOrganizer.sortDraftsFirst(_myListings);
  }

  void _selectFilter(String filter) {
    if (filter == _selectedFilter) return;
    setState(() => _selectedFilter = filter);
    _loadListings();
  }

  /// Resets to page 0 for whatever `_selectedFilter` currently is. Bound
  /// directly to RefreshIndicator.onRefresh and the error state's retry
  /// button, and called after actions (add/edit a listing, verify a phone,
  /// endorse) whose effect on this page isn't safe to predict locally.
  Future<void> _loadListings() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
      _hasNext = true;
    });
    await _fetchPage(page: 0, isFirstPage: true);
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasNext) return;
    setState(() => _loadingMore = true);
    await _fetchPage(page: _nextPage, isFirstPage: false);
  }

  Future<void> _fetchPage(
      {required int page, required bool isFirstPage}) async {
    try {
      final json = await ApiService.get(
        '/api/v2/properties/my-listings?page=$page&size=$_pageSize&filter=$_selectedFilter',
      );
      if (!mounted) return;
      // A malformed envelope throws here and falls into the catch below,
      // which shows the retry state, instead of rendering silent zeros.
      final result = MyListingsPage.fromJson(json as Map<String, dynamic>);
      setState(() {
        if (isFirstPage) {
          _myListings = List.of(result.items);
        } else {
          _myListings.addAll(result.items);
        }
        _nextPage = page + 1;
        _hasNext = result.hasNext;
        _totalCount = result.counts.total;
        _draftsCount = result.counts.drafts;
        _availableCount = result.counts.available;
        _rentedCount = result.counts.rented;
        _verifiedCount = result.counts.verified;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      final message = _userMessage(
        e,
        isFirstPage
            ? 'Something went wrong. Please try again.'
            : "Couldn't load more listings. Please try again.",
      );
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (isFirstPage) _loadError = message;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  /// Fetches the full record for [listing]'s id (GET /api/properties/{id})
  /// so the edit wizard has everything to prefill -- `_myListings` items
  /// come from the slim v2 list endpoint (no description, amenities,
  /// deposit terms, etc.), so passing one straight into AddPropertyPage
  /// would silently blank those fields out on the edit form. Returns null,
  /// after telling the user why, when the full listing cannot be loaded:
  /// there is no safe partial form to fall back to.
  Future<Property?> _fetchFullProperty(Property listing) async {
    if (listing.id == null) return null;
    try {
      final json = await ApiService.get('/api/properties/${listing.id}');
      return Property.fromJson(json as Map<String, dynamic>);
    } catch (e) {
      if (mounted) {
        final reason = _userMessage(e, 'Something went wrong.');
        final message = "Couldn't load full listing details: $reason";
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
      return null;
    }
  }

  /// Applies a local mutation that may move [updated] into or out of one
  /// or more of the PUBLISHED/DRAFT/RENTED buckets (toggling availability,
  /// publishing a draft): adjusts the matching server-provided counts by
  /// however many buckets it entered or left, and removes the item from
  /// `_myListings` if it no longer matches `_selectedFilter` -- filtering
  /// happens server-side now, so a row that stops matching the currently
  /// selected chip has to leave the visible list, not just update in
  /// place.
  void _applyBucketMutation(int index, Property previous, Property updated) {
    for (final bucket in [
      LandlordListingOrganizer.filterPublished,
      LandlordListingOrganizer.filterDraft,
      LandlordListingOrganizer.filterRented,
    ]) {
      final was = LandlordListingOrganizer.matches(previous, bucket);
      final now = LandlordListingOrganizer.matches(updated, bucket);
      if (was == now) continue;
      final delta = now ? 1 : -1;
      switch (bucket) {
        case LandlordListingOrganizer.filterPublished:
          _availableCount += delta;
        case LandlordListingOrganizer.filterDraft:
          _draftsCount += delta;
        case LandlordListingOrganizer.filterRented:
          _rentedCount += delta;
      }
    }
    if (LandlordListingOrganizer.matches(updated, _selectedFilter)) {
      _myListings[index] = updated;
    } else {
      _myListings.removeAt(index);
    }
  }

  Future<void> _toggleAvailability(Property property) async {
    if (property.id == null || _isBusy(property)) return;

    if (property.available) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surfaceRaised,
          title: const Text('Mark as Rented?',
              style: TextStyle(color: Colors.white)),
          content: const Text(
            'This listing will disappear from discovery. You can mark it available again anytime.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel',
                  style: TextStyle(color: AppColors.textTertiary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Mark as Rented'),
            ),
          ],
        ),
      );
      if (confirm != true) return;
    }

    final index = _myListings.indexWhere((p) => p.id == property.id);
    if (index == -1) return;
    final previous = _myListings[index];
    final updated = previous.copyWith(available: !previous.available);
    final countsSnapshot = (_draftsCount, _availableCount, _rentedCount);

    // Flip the switch immediately -- don't make the user wait on a round
    // trip (and a full-list reload) just to see their own tap reflected.
    // Revert in place if the server rejects it.
    setState(() {
      _busyIds.add(property.id!);
      _applyBucketMutation(index, previous, updated);
    });
    try {
      await ApiService.patch('/api/properties/${property.id}/availability', {
        'available': updated.available,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _draftsCount = countsSnapshot.$1;
        _availableCount = countsSnapshot.$2;
        _rentedCount = countsSnapshot.$3;
        // The row may have been removed by _applyBucketMutation above (if
        // the toggle took it out of the currently selected filter); put it
        // back at the same spot rather than assuming it's still there.
        final stillThere = _myListings.indexWhere((p) => p.id == property.id);
        if (stillThere != -1) {
          _myListings[stillThere] = previous;
        } else {
          _myListings.insert(index.clamp(0, _myListings.length), previous);
        }
      });
      final message = _userMessage(
        e,
        "Couldn't update availability. Please try again.",
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busyIds.remove(property.id));
    }
  }

  Future<void> _deleteListing(Property property) async {
    if (property.id == null || _isBusy(property)) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surfaceRaised,
        title:
            const Text('Delete Listing', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Are you sure you want to delete this listing?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textTertiary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.destructive),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final index = _myListings.indexWhere((p) => p.id == property.id);
    if (index == -1) return;
    final removed = _myListings[index];
    final countsSnapshot =
        (_totalCount, _draftsCount, _availableCount, _rentedCount);

    // Remove immediately; put it back at the same spot if the delete
    // fails, rather than blocking on a reload just to show the same list
    // minus one row.
    setState(() {
      _busyIds.add(property.id!);
      _myListings.removeAt(index);
      _totalCount = (_totalCount - 1).clamp(0, _totalCount);
      if (LandlordListingOrganizer.matches(
          removed, LandlordListingOrganizer.filterPublished)) {
        _availableCount = (_availableCount - 1).clamp(0, _availableCount);
      }
      if (LandlordListingOrganizer.matches(
          removed, LandlordListingOrganizer.filterDraft)) {
        _draftsCount = (_draftsCount - 1).clamp(0, _draftsCount);
      }
      if (LandlordListingOrganizer.matches(
          removed, LandlordListingOrganizer.filterRented)) {
        _rentedCount = (_rentedCount - 1).clamp(0, _rentedCount);
      }
    });
    try {
      await ApiService.delete('/api/properties/${property.id}');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _myListings.insert(index.clamp(0, _myListings.length), removed);
        _totalCount = countsSnapshot.$1;
        _draftsCount = countsSnapshot.$2;
        _availableCount = countsSnapshot.$3;
        _rentedCount = countsSnapshot.$4;
      });
      final message = _userMessage(
        e,
        "Couldn't delete this listing. Please try again.",
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busyIds.remove(property.id));
    }
  }

  Future<void> _verifyGps(Property property) async {
    if (property.id == null || _isBusy(property)) return;

    final position = await LocationService.getVerificationPosition();
    if (position == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'Could not get your location. Check that location services are enabled.')),
      );
      return;
    }

    final index = _myListings.indexWhere((p) => p.id == property.id);

    setState(() => _busyIds.add(property.id!));
    try {
      final res = await ApiService.post(
          '/api/properties/${property.id}/verify-gps',
          LocationService.verificationPayload(position));
      if (!mounted) return;
      if (index != -1) {
        // Adopt the two flags from the server's response instead of
        // flipping gpsVerified locally: verify-gps also recomputes the
        // overall `verified` flag (phone + GPS + photos), which a local
        // flip would leave stale -- both on the card's badge and in
        // _verifiedCount below, which (unlike the filter-chip counts)
        // has no per-mutation bucket logic of its own to catch this.
        // Nothing else on the row changes with a GPS check.
        final result = GpsVerification.fromJson(res as Map<String, dynamic>);
        final current = _myListings[index];
        final wasVerified = current.verified;
        final updated = current.copyWith(
          verified: result.verified,
          gpsVerified: result.gpsVerified,
        );
        setState(() {
          _myListings[index] = updated;
          if (updated.verified && !wasVerified) _verifiedCount++;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              '📍 On-Site GPS Location Verified! Your physical presence has been confirmed at this property.'),
          backgroundColor: AppColors.verified,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final message = _userMessage(
        e,
        "Couldn't verify this location. Please try again.",
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(property.id));
    }
  }

  Future<void> _publishDraft(Property property) async {
    if (property.id == null || _isBusy(property)) return;

    final index = _myListings.indexWhere((p) => p.id == property.id);

    setState(() => _busyIds.add(property.id!));
    try {
      await ApiService.patch('/api/properties/${property.id}/publish', {});
      if (!mounted) return;
      if (index != -1) {
        final previous = _myListings[index];
        final updated = previous.copyWith(status: 'PUBLISHED');
        setState(() {
          _applyBucketMutation(index, previous, updated);
          _sortListings();
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing published')),
      );
    } catch (e) {
      if (!mounted) return;
      final violations =
          e is ApiException ? e.violations : const <PublicationViolation>[];
      final proceedToWizard = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppColors.surfaceRaised,
          title: const Text('Could not publish',
              style: TextStyle(color: Colors.white)),
          content: Text(
            violations.isEmpty
                ? 'This usually means your phone isn\'t verified yet. Open the listing to verify and publish?'
                : 'Fix these before publishing:\n${publicationBulletList(violations)}',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Open Listing')),
          ],
        ),
      );
      if (proceedToWizard == true && mounted) {
        final full = await _fetchFullProperty(property);
        if (full == null || !mounted) return;
        final updated = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              builder: (_) => AddPropertyPage(editingProperty: full)),
        );
        if (updated == true) _loadListings();
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(property.id));
    }
  }

  void _shareLandlordEndorsement(Property property) async {
    final token = property.endorsementToken ?? '';
    final ownerPhone = (property.ownerVerifyPhone ?? '').replaceAll(' ', '');
    final ownerName = property.ownerVerifyName ?? 'Landlord';
    final title = property.title;

    final msg = Uri.encodeComponent(
      'Hi $ownerName, I listed $title on Roost. Please open the link below to confirm me as your caretaker & grant the Landlord Endorsement trust badge:\n\nhttps://roost.app/endorse?token=$token',
    );

    final cleanPhone = ownerPhone.replaceAll('+', '');
    final whatsappUri = Uri.parse('https://wa.me/$cleanPhone?text=$msg');

    if (cleanPhone.isNotEmpty && await canLaunchUrl(whatsappUri)) {
      await launchUrl(whatsappUri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => EndorsementPage(
              initialToken: token,
              onEndorsed: _loadListings,
            ),
          ),
        );
      }
    }
  }

  /// Opens the endorsement page for an already endorsed listing. The page
  /// needs the full listing, which the slim list item cannot supply, so it
  /// is loaded first; [_fetchFullProperty] reports a failure.
  Future<void> _viewEndorsementBadge(Property property) async {
    if (_isBusy(property) || property.id == null) return;
    setState(() => _busyIds.add(property.id!));
    final full = await _fetchFullProperty(property);
    if (!mounted) return;
    setState(() => _busyIds.remove(property.id));
    if (full == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EndorsementPage(
          initialToken: full.endorsementToken,
          property: full,
        ),
      ),
    );
  }

  Widget _buildStatsHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.zinc900,
            AppColors.slate900.withValues(alpha: 0.9),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: AppColors.accent.withValues(alpha: 0.08),
            blurRadius: 16,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildStatItem(
            'Total Listings',
            _totalCount,
            Icons.home_work_outlined,
            Colors.white,
            'ALL',
          ),
          Container(width: 1, height: 36, color: AppColors.border),
          _buildStatItem(
            'Drafts',
            _draftsCount,
            Icons.edit_note_rounded,
            AppColors.warning,
            'DRAFT',
          ),
          Container(width: 1, height: 36, color: AppColors.border),
          _buildStatItem(
            'Available',
            _availableCount,
            Icons.check_circle_outline_rounded,
            AppColors.accent,
            'PUBLISHED',
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
      String label, int value, IconData icon, Color color, String filterKey) {
    final isSelected = _selectedFilter == filterKey;

    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        _selectFilter(filterKey);
      },
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 16),
                const SizedBox(width: 6),
                TweenAnimationBuilder<int>(
                  tween: IntTween(begin: 0, end: value),
                  duration: AppColors.durationMedium,
                  builder: (context, val, _) {
                    return Text(
                      '$val',
                      style: AppTextStyles.sectionHeader.copyWith(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : AppColors.textTertiary,
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChipsRow() {
    final filterOptions = [
      {'key': 'ALL', 'label': 'All ($_totalCount)'},
      {'key': 'PUBLISHED', 'label': 'Available ($_availableCount)'},
      {'key': 'DRAFT', 'label': 'Drafts ($_draftsCount)'},
      {'key': 'RENTED', 'label': 'Rented ($_rentedCount)'},
    ];

    return Container(
      height: 40,
      margin: const EdgeInsets.only(bottom: 16),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: filterOptions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final option = filterOptions[index];
          final key = option['key'] as String;
          final label = option['label'] as String;
          final isSelected = _selectedFilter == key;

          return ChoiceChip(
            selected: isSelected,
            label: Text(label),
            labelStyle: TextStyle(
              color: isSelected ? Colors.black : Colors.white70,
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
            ),
            selectedColor: Colors.white,
            backgroundColor: AppColors.surface,
            side: BorderSide(
              color: isSelected ? Colors.white : AppColors.border,
              width: 1,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onSelected: (selected) {
              if (selected) {
                HapticFeedback.selectionClick();
                _selectFilter(key);
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildVerificationCenterBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.verifiedDark, AppColors.slate900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.verified.withValues(alpha: 0.4)),
        boxShadow: [
          BoxShadow(
            color: AppColors.verified.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: AppColors.verifiedTint,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.verified_user_rounded,
                color: AppColors.verified, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Landlord Verification Center',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  _totalCount == 0
                      ? 'Complete account & listing proof checks'
                      : '$_verifiedCount/$_totalCount Listings Fully Verified',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const LandlordVerificationHubPage()),
              ).then((_) => _loadListings());
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.verified,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('Manage',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildSkeletonLoading() {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
      itemCount: 4,
      itemBuilder: (_, __) => const _LandlordCardSkeleton(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded,
                color: AppColors.textTertiary, size: 56),
            const SizedBox(height: 14),
            const Text(
              'Couldn\'t load your listings',
              style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              _loadError ?? 'Check your connection and try again.',
              style: TextStyle(color: AppColors.textTertiary, fontSize: 13),
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: _loadListings,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.4,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.business_center_outlined,
                  color: AppColors.textTertiary, size: 56),
              const SizedBox(height: 14),
              Text(
                _selectedFilter == 'ALL'
                    ? 'No properties listed yet'
                    : 'No $_selectedFilter listings',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Tap the "+" button on Home feed to add a new listing',
                style: TextStyle(color: AppColors.textTertiary, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Already filtered and sorted server-side for _selectedFilter -- see
    // the class doc on `_myListings`.
    final displayedListings = _myListings;
    final bottomInset = 16 + MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text('My Listings',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? _buildSkeletonLoading()
          : (_myListings.isEmpty && _loadError != null)
              ? _buildErrorState()
              : RefreshIndicator(
                  color: Colors.white,
                  backgroundColor: AppColors.surfaceRaised,
                  onRefresh: _loadListings,
                  child: CustomScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            children: [
                              _buildVerificationCenterBanner(),
                              _buildStatsHeader(),
                              _buildFilterChipsRow(),
                            ],
                          ),
                        ),
                      ),
                      if (displayedListings.isEmpty)
                        SliverToBoxAdapter(child: _buildEmptyState())
                      else
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                              16, 0, 16, _hasNext ? 0 : bottomInset),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (context, index) {
                                final property = displayedListings[index];
                                return TweenAnimationBuilder<double>(
                                  tween: Tween(begin: 0.0, end: 1.0),
                                  duration: Duration(
                                      milliseconds: 400 + (index * 50)),
                                  curve: Curves.easeOutCubic,
                                  builder: (context, value, child) {
                                    return Opacity(
                                      opacity: value,
                                      child: Transform.translate(
                                        offset: Offset(0, 20 * (1 - value)),
                                        child: child,
                                      ),
                                    );
                                  },
                                  child: LandlordPropertyCard(
                                    key: ValueKey(property.id),
                                    property: property,
                                    isBusy: _isBusy(property),
                                    onEdit: () async {
                                      if (_isBusy(property) ||
                                          property.id == null) {
                                        return;
                                      }
                                      setState(
                                          () => _busyIds.add(property.id!));
                                      final full =
                                          await _fetchFullProperty(property);
                                      // `context` here is the SliverChildBuilderDelegate
                                      // builder's own local BuildContext (it shadows
                                      // State.context) -- guard it with its own
                                      // `.mounted`, not the State's `mounted` getter;
                                      // the two are unrelated as far as the analyzer
                                      // (and, in principle, actual disposal timing) go.
                                      if (!context.mounted) return;
                                      if (full == null) {
                                        setState(
                                            () => _busyIds.remove(property.id));
                                        return;
                                      }
                                      final updated =
                                          await Navigator.push<bool>(
                                        context,
                                        MaterialPageRoute(
                                            builder: (_) => AddPropertyPage(
                                                editingProperty: full)),
                                      );
                                      if (!context.mounted) return;
                                      setState(
                                          () => _busyIds.remove(property.id));
                                      if (updated == true) _loadListings();
                                    },
                                    onDelete: () => _deleteListing(property),
                                    onToggleAvailability: (_) =>
                                        _toggleAvailability(property),
                                    onPublish: () => _publishDraft(property),
                                    onViewApplications: () =>
                                        _viewApplications(property),
                                    onVerifyGps: () => _verifyGps(property),
                                    onShareEndorsement: () =>
                                        _shareLandlordEndorsement(property),
                                    onViewEndorsementBadge: () =>
                                        _viewEndorsementBadge(property),
                                  ),
                                );
                              },
                              childCount: displayedListings.length,
                            ),
                          ),
                        ),
                      if (_hasNext && displayedListings.isNotEmpty)
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset),
                          sliver: SliverToBoxAdapter(
                            child: Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 16),
                                child: _loadingMore
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2.4,
                                            color: Colors.white70),
                                      )
                                    // Placeholder height so the sliver's presence
                                    // (and thus the scroll-distance-to-bottom the
                                    // _onScroll threshold measures against) doesn't
                                    // change the instant a page finishes loading.
                                    : const SizedBox(width: 22, height: 22),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }

  void _viewApplications(Property property) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.65,
          maxChildSize: 0.92,
          minChildSize: 0.45,
          expand: false,
          builder: (context, scrollController) {
            return ApplicationsBottomSheet(
                property: property, scrollController: scrollController);
          },
        );
      },
    );
  }
}

class _LandlordCardSkeleton extends StatelessWidget {
  const _LandlordCardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceRaised,
      highlightColor: Colors.white.withValues(alpha: 0.08),
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        height: 160,
        decoration: BoxDecoration(
          color: AppColors.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

class ApplicationsBottomSheet extends StatefulWidget {
  final Property property;
  final ScrollController scrollController;

  const ApplicationsBottomSheet({
    super.key,
    required this.property,
    required this.scrollController,
  });

  @override
  State<ApplicationsBottomSheet> createState() =>
      _ApplicationsBottomSheetState();
}

class _ApplicationsBottomSheetState extends State<ApplicationsBottomSheet> {
  List<dynamic> _applications = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fetchApplications();
  }

  Future<void> _fetchApplications() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ApiService.get(
          '/api/applications/property/${widget.property.id}');
      if (!mounted) return;
      setState(() {
        _applications = list as List;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _userMessage(
          e,
          'Could not load the applications. Please try again.',
        );
        _loading = false;
      });
    }
  }

  Future<void> _updateStatus(int id, String status) async {
    try {
      await ApiService.put('/api/applications/$id/status', {'status': status});
      if (!mounted) return;
      HapticFeedback.lightImpact();
      _fetchApplications();
    } catch (e) {
      if (!mounted) return;
      final message = _userMessage(
        e,
        "Couldn't update this application. Please try again.",
      );
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Handle bar
        Center(
          child: Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.textTertiary,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.assignment_ind_outlined,
                  color: AppColors.accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rental Applications',
                      style: AppTextStyles.title
                          .copyWith(color: Colors.white, fontSize: 17),
                    ),
                    Text(
                      widget.property.title,
                      style: AppTextStyles.caption.copyWith(
                          color: AppColors.textSecondary, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(color: AppColors.border, height: 1),
        Expanded(
          child: _loading
              ? _buildBottomSheetSkeleton()
              : _error != null
                  ? Center(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: AppColors.destructive),
                      ),
                    )
                  : _applications.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.inbox_outlined,
                                  color: AppColors.textTertiary, size: 48),
                              const SizedBox(height: 12),
                              Text(
                                'No applications submitted yet',
                                style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: widget.scrollController,
                          padding: const EdgeInsets.all(16),
                          itemCount: _applications.length,
                          itemBuilder: (context, index) {
                            final app = _applications[index];
                            final status = app['status'] ?? 'PENDING';
                            final monthlyIncome = app['monthlyIncome'] ?? 0.0;
                            final nationalId = app['nationalId'] ?? 'N/A';
                            final employment = app['employmentStatus'] ?? 'N/A';
                            final fullName = app['fullName'] ?? 'Applicant';
                            final initial = fullName.isNotEmpty
                                ? fullName[0].toUpperCase()
                                : 'A';

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceRaised,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundColor: AppColors.accent
                                            .withValues(alpha: 0.15),
                                        child: Text(
                                          initial,
                                          style: const TextStyle(
                                              color: AppColors.accent,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              fullName,
                                              style:
                                                  AppTextStyles.body.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            Text(
                                              'Employment: $employment',
                                              style: AppTextStyles.caption
                                                  .copyWith(
                                                color: AppColors.textSecondary,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      _buildApplicationStatusBadge(status),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        'National ID: $nationalId',
                                        style: AppTextStyles.caption.copyWith(
                                            color: AppColors.textTertiary,
                                            fontSize: 12),
                                      ),
                                      Text(
                                        'Income: ${CountryService.price(monthlyIncome)}',
                                        style: AppTextStyles.body.copyWith(
                                          color: AppColors.accent,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (status == 'PENDING') ...[
                                    const SizedBox(height: 14),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                          onPressed: () => _updateStatus(
                                              app['id'], 'REJECTED'),
                                          style: TextButton.styleFrom(
                                              foregroundColor:
                                                  AppColors.destructive),
                                          child: const Text('Reject'),
                                        ),
                                        const SizedBox(width: 8),
                                        ElevatedButton(
                                          onPressed: () => _updateStatus(
                                              app['id'], 'APPROVED'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: Colors.white,
                                            foregroundColor: Colors.black,
                                            shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8)),
                                          ),
                                          child: const Text('Approve',
                                              style: TextStyle(
                                                  fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
        ),
      ],
    );
  }

  Widget _buildBottomSheetSkeleton() {
    return Shimmer.fromColors(
      baseColor: AppColors.surfaceRaised,
      highlightColor: Colors.white.withValues(alpha: 0.08),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: 3,
        itemBuilder: (_, __) => Container(
          margin: const EdgeInsets.only(bottom: 12),
          height: 100,
          decoration: BoxDecoration(
            color: AppColors.surfaceRaised,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildApplicationStatusBadge(String status) {
    Color bg;
    Color fg;
    if (status == 'APPROVED') {
      bg = AppColors.verified.withValues(alpha: 0.15);
      fg = AppColors.verified;
    } else if (status == 'REJECTED') {
      bg = AppColors.error.withValues(alpha: 0.15);
      fg = AppColors.destructive;
    } else {
      bg = AppColors.warning.withValues(alpha: 0.15);
      fg = AppColors.warning;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }
}
