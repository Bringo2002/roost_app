import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:roost_app/config.dart';
import 'package:roost_app/controllers/property_detail_controller.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/l10n/property_labels.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/pages/chat/chat_room_page.dart';
import 'package:roost_app/pages/search/apply_page.dart';
import 'package:roost_app/pages/search/in_app_map_page.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/listing_event_service.dart';
import 'package:roost_app/services/nearby_places_service.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/theme/app_text_styles.dart';
import 'package:roost_app/widgets/common/hero_fade_route.dart';
import 'package:roost_app/widgets/property/property_card.dart';
import 'package:roost_app/widgets/property_detail/amenities_section.dart';
import 'package:roost_app/widgets/property_detail/community_check_prompt.dart';
import 'package:roost_app/widgets/property_detail/community_check_sheet.dart';
import 'package:roost_app/widgets/property_detail/dual_contact_card.dart';
import 'package:roost_app/widgets/property_detail/free_viewings_banner.dart';
import 'package:roost_app/widgets/property_detail/glass_icon_button.dart';
import 'package:roost_app/widgets/property/property_image.dart';
import 'package:roost_app/widgets/property/thumbnail_first_image.dart';
import 'package:roost_app/widgets/property_detail/hero_media_gallery.dart';
import 'package:roost_app/widgets/property_detail/fair_price_indicator.dart';
import 'package:roost_app/widgets/property_detail/listing_caution_card.dart';
import 'package:roost_app/widgets/property_detail/map_preview_tap_target.dart';
import 'package:roost_app/widgets/property_detail/nearby_facility_chip.dart';
import 'package:roost_app/widgets/property_detail/property_bottom_bar.dart';
import 'package:roost_app/widgets/property_detail/quick_stats_row.dart';
import 'package:roost_app/widgets/property_detail/report_sheet.dart';
import 'package:roost_app/widgets/property_detail/section_header.dart';
import 'package:roost_app/widgets/property_detail/trust_verification_card.dart';
import 'package:roost_app/widgets/property_detail/verification_badges.dart';
import 'package:roost_app/widgets/property_detail/move_in_cost_calculator_card.dart';
import 'package:roost_app/widgets/property_detail/market_price_index_card.dart';
import 'package:roost_app/widgets/property_detail/inspection_action_card.dart';

class PropertyDetailPage extends StatefulWidget {
  const PropertyDetailPage({super.key, required this.property});

  final Property property;

  /// The route to open this page from a listing card, so the card's photo
  /// can fly into the header. See [heroFadeRoute] for why it is not a plain
  /// [MaterialPageRoute].
  static Route<T> route<T>(Property property) {
    return heroFadeRoute<T>(
      builder: (_) => PropertyDetailPage(property: property),
    );
  }

  @override
  State<PropertyDetailPage> createState() => _PropertyDetailPageState();
}

/// The corner radius for the Hero-flown property photo at a given point
/// in its card-to-detail (or detail-to-card) flight.
///
/// The card this flight starts (or, on a pop, ends) at has rounded
/// corners ([PropertyCard.cardCornerRadius]); the full-bleed detail-page
/// header it flies to (or from) has none. `t` runs 0 -> 1 from
/// `direction`'s "from" state to its "to" state, so which literal radius
/// belongs at which end flips with `direction`. Without this
/// interpolation, the image's corners would just snap from rounded to
/// square the instant the flight starts, rather than un-rounding
/// smoothly alongside the resize.
///
/// A standalone top-level function -- rather than inlined in the private
/// [_PropertyDetailPageState]'s flight-shuttle builder -- so the
/// direction-aware math can be unit tested on its own, without needing
/// to drive an actual Hero flight through a widget tree.
@visibleForTesting
BorderRadius heroFlightCornerRadius(HeroFlightDirection direction, double t) {
  final beginRadius = direction == HeroFlightDirection.push
      ? BorderRadius.circular(PropertyCard.cardCornerRadius)
      : BorderRadius.zero;
  final endRadius = direction == HeroFlightDirection.push
      ? BorderRadius.zero
      : BorderRadius.circular(PropertyCard.cardCornerRadius);
  return BorderRadius.lerp(beginRadius, endRadius, t)!;
}

class _PropertyDetailPageState extends State<PropertyDetailPage> with SingleTickerProviderStateMixin {
  late final PropertyDetailController _controller;
  late final AnimationController _entranceController;
  late final Animation<double> _entranceFade;
  late final Animation<Offset> _entranceSlide;
  List<Property> _similarListings = [];

  /// Copy of [widget.property] with facilities re-fetched on open. Nearby
  /// facilities are filled in by the backend a few seconds after GPS
  /// verification, so the object handed in from a list or dashboard fetched
  /// earlier can legitimately be missing them.
  Property? _refreshed;

  Property get _property => _refreshed ?? widget.property;

  /// Email of the signed-in user, used to hide Apply on their own listing.
  /// Null until loaded or when nobody is signed in, which hides Apply.
  String? _viewerEmail;

  @override
  void initState() {
    super.initState();
    _controller = PropertyDetailController(property: widget.property)..init();
    _entranceController = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
    _entranceFade = CurvedAnimation(parent: _entranceController, curve: Curves.easeOut);
    _entranceSlide = Tween<Offset>(begin: const Offset(0, 0.03), end: Offset.zero)
        .animate(CurvedAnimation(parent: _entranceController, curve: Curves.easeOut));
    _entranceController.forward();
    _fetchSimilarListings();
    _refreshNearbyFacilities();
    _loadViewerEmail();
    final propertyId = widget.property.id;
    if (propertyId != null) {
      ListingEventService.instance.track(propertyId, ListingEventType.click);
    }
  }
  
  Future<void> _fetchSimilarListings() async {
    if (_property.id == null) return;
    try {
      final response = await ApiService.get('/api/properties/${_property.id}/similar');
      if (response is Map && response['data'] is List) {
        if (mounted) {
          setState(() {
            _similarListings = (response['data'] as List).map((p) => Property.fromJson(p)).toList();
          });
        }
      } else if (response is List) {
        if (mounted) {
          setState(() {
            _similarListings = response.map((p) => Property.fromJson(p)).toList();
          });
        }
      }
    } catch (e) {
      debugPrint('Failed to load similar listings for property ${_property.id}: $e');
    }
  }

  /// Populates nearby amenities for the listing in two steps, showing the
  /// first before starting the second.
  ///
  /// 1. The backend's list, when the listing arrived without one (the
  ///    server fills it a few seconds after GPS verification).
  /// 2. Google Places, for every category that list does not have. The
  ///    server covers only mall, hospital, supermarket, pharmacy and school,
  ///    so this is what adds bank, restaurant, police, bus station and
  ///    petrol station, and everything for a listing the server never
  ///    looked up. The server's entries are kept as they are.
  ///
  /// Best-effort: any failure just leaves out what could not be found.
  Future<void> _refreshNearbyFacilities() async {
    final id = widget.property.id;
    if (id == null) return;

    var known = widget.property.nearbyFacilities;

    if (known.isEmpty) {
      try {
        final response = await ApiService.get('/api/properties/$id');
        if (response is Map) {
          final fresh = Property.fromJson(Map<String, dynamic>.from(response));
          if (fresh.nearbyFacilities.isNotEmpty) {
            known = fresh.nearbyFacilities;
            if (!mounted) return;
            setState(() {
              _refreshed = widget.property.copyWith(nearbyFacilities: known);
            });
          }
        }
      } catch (e) {
        debugPrint('Backend nearby facilities fetch failed for $id: $e');
      }
    }

    final lat = _property.latitude;
    final lng = _property.longitude;
    if (lat == null || lng == null || lat == 0 || lng == 0) return;

    try {
      final completed = await NearbyPlacesService.fillMissing(
        latitude: lat,
        longitude: lng,
        known: known,
      );
      if (!mounted || completed.length == known.length) return;
      setState(() {
        _refreshed = widget.property.copyWith(nearbyFacilities: completed);
      });
    } catch (e) {
      debugPrint('Places API nearby facilities fetch failed for $id: $e');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _callPrimaryContact() {
    final phone = _property.primaryViewingPhone;
    if (phone.isNotEmpty) launchUrl(Uri.parse('tel:$phone'));
  }

  Future<void> _loadViewerEmail() async {
    final email = await AuthService.getUserEmail();
    if (!mounted) return;
    setState(() => _viewerEmail = email);
  }

  Future<void> _openApply() async {
    final id = _property.id;
    if (id == null) return;
    final applied = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ApplyPage(propertyId: id, propertyTitle: _property.title),
      ),
    );
    if (applied != true || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.applySuccess)),
    );
  }

  void _openChat() {
    if (_property.owner != null) {
      final propertyId = _property.id;
      if (propertyId != null) {
        ListingEventService.instance.track(propertyId, ListingEventType.chatStarted);
      }
      Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomPage(partner: _property.owner!)));
    }
  }

  void _navigateToMap() {
    HapticFeedback.lightImpact();
    Navigator.push(context, MaterialPageRoute(builder: (_) => InAppMapPage(property: _property)));
  }

  void _shareListing() {
    HapticFeedback.lightImpact();
    final p = _property;
    final link = p.id != null ? '${AppConfig.baseUrl}/api/properties/${p.id}' : AppConfig.baseUrl;
    final shareText = p.shareText(
      AppLocalizations.of(context)!,
      price: CountryService.pricePerMonthFor(p.country, p.price),
      link: link,
    );
    Share.share(shareText, subject: p.title);
  }

  void _showVerificationDetails() => TrustVerificationCard.showDetails(context, _property);

  /// First photo URL, same precedence [PropertyCard] uses to pick the
  /// image its own Hero wraps. Used to keep the Hero flight showing the
  /// exact same flat photo the card animated from -- see
  /// [_buildHeroFlightShuttle] for why the flight can't just show
  /// [HeroMediaGallery] itself.
  String? get _coverPhotoUrl {
    final url = _property.imageUrl;
    if (url != null && url.trim().isNotEmpty) return url;
    for (final candidate in _property.imageUrls) {
      if (candidate.trim().isNotEmpty) return candidate;
    }
    return null;
  }

  /// Renders the Hero *in flight*, deliberately simpler than the landed
  /// [HeroMediaGallery]. Flutter's default flightShuttleBuilder reparents
  /// the destination Hero child -- the full gallery, with its PageView,
  /// dot indicator, and a photo-counter chip built on `BackdropFilter` --
  /// into the overlay and re-lays-it-out at a new size on every single
  /// frame of the ~300ms flight. `BackdropFilter` has to re-sample and
  /// blur the backdrop at each of those sizes, which is expensive enough
  /// to drop frames mid-flight; that's what reads as a janky, not-smooth
  /// expand. A plain `CachedNetworkImage` costs almost nothing to
  /// rescale, so the flight stays smooth and the interactive gallery
  /// chrome only appears once the image has finished landing at full
  /// size -- which is also how this kind of shared-element transition
  /// looks in other polished apps.
  Widget _buildHeroFlightShuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    final url = _coverPhotoUrl;
    final image = url == null
        ? Container(
            color: AppColors.surface,
            child: const Center(
              child: Icon(Icons.home_outlined, color: AppColors.grey700, size: 64),
            ),
          )
        : ThumbnailFirstImage(
            url: url,
            // The card's decode width and copy of the photo, so the card's
            // already-decoded image is reused and the flight shows it from its
            // first frame.
            memCacheWidth: propertyPhotoMemCacheWidth(context),
            fadeInDuration: Duration.zero,
          );

    return AnimatedBuilder(
      animation: animation,
      child: image,
      builder: (context, child) => ClipRRect(
        borderRadius: heroFlightCornerRadius(direction, animation.value),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      bottomNavigationBar: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => PropertyBottomBar(
          property: _property,
          onCall: _callPrimaryContact,
          onChat: _openChat,
          onApply: canApplyFor(_property, _viewerEmail) ? _openApply : null,
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
        slivers: [
          SliverAppBar(
            expandedHeight: kHeroMediaHeight,
            pinned: true,
            stretch: true,
            backgroundColor: AppColors.background,
            elevation: 0,
            title: Text(_property.title, style: AppTextStyles.title),
            // The leading slot is 56 wide; 6 of padding leaves the button its
            // full 44 (8 would squeeze it to 40, below the touch-target minimum).
            leading: Padding(
              padding: const EdgeInsets.all(6),
              child: GlassIconButton(
                icon: Icons.arrow_back,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.pop(context);
                },
              ),
            ),
            actions: [
              if (_property.id != null)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ListenableBuilder(
                    listenable: _controller,
                    builder: (context, _) => GlassIconButton(
                      icon: Icons.favorite_border,
                      tooltip: _controller.isFavorite
                          ? AppLocalizations.of(context)!.propertyCardRemoveFromFavorites
                          : AppLocalizations.of(context)!.propertyCardAddToFavorites,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        _controller.toggleFavorite();
                      },
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_controller.isFavorite),
                        tween: Tween(begin: 0.6, end: 1.0),
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.elasticOut,
                        builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                        child: Icon(
                          _controller.isFavorite ? Icons.favorite : Icons.favorite_border,
                          color: _controller.isFavorite ? AppColors.favoriteActive : AppColors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: GlassIconButton(
                  icon: Icons.share_outlined,
                  tooltip: MaterialLocalizations.of(context).shareButtonLabel,
                  onTap: _shareListing,
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
              background: _property.id != null
                  ? Hero(
                      tag: 'property-image-${_property.id}',
                      flightShuttleBuilder: _buildHeroFlightShuttle,
                      // Hero.curve governs the flight (per the framework's
                      // own _HeroFlightManifest.animation: the destination
                      // Hero's curve wins on both push and pop -- so this
                      // is the only place this needs setting). The
                      // default fastOutSlowIn has a slight ease-in before
                      // it gets moving, which reads as a hesitation; a
                      // photo growing into the header should start moving
                      // immediately and settle smoothly, with no bounce.
                      curve: Curves.easeOutCubic,
                      // See the matching flag on PropertyImage's Hero for
                      // why this is needed on both ends.
                      transitionOnUserGestures: true,
                      child: HeroMediaGallery(property: _property),
                    )
                  : HeroMediaGallery(property: _property),
            ),
          ),
          ..._buildBodySlivers().map((sliver) => SliverToBoxAdapter(
            child: FadeTransition(
              opacity: _entranceFade,
              child: SlideTransition(
                position: _entranceSlide,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: sliver,
                ),
              ),
            ),
          )),
        ],
      ),
    );
  }

  List<Widget> _buildBodySlivers() {
    final l10n = AppLocalizations.of(context)!;
    final p = _property;
    return [
      // Section 1: Title & Stats
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),
          Text(p.title, style: const TextStyle(color: AppColors.textPrimary, fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: -0.4)),
          if (p.buildingName != null && p.buildingName!.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(l10n.propertyDetailAtBuilding(p.buildingName!), style: const TextStyle(color: AppColors.grey400, fontSize: 15, fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 8),

          Row(
            children: [
              const Icon(Icons.location_on_outlined, color: AppColors.grey500, size: 16),
              const SizedBox(width: 4),
              Expanded(child: Text(p.location, style: TextStyle(color: AppColors.grey400, fontSize: 14))),
            ],
          ),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              if (_controller.distanceLabel == null) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceRaised,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.near_me_outlined, color: AppColors.grey300, size: 13),
                      const SizedBox(width: 6),
                      Text(_controller.distanceLabel!, style: const TextStyle(color: AppColors.grey300, fontSize: 12, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              );
            },
          ),
          // 8, not 16: each badge now sits in a 44px-tall touch slot, which
          // already adds 8 above the 28px pill. Keeps the pills where they were.
          const SizedBox(height: 8),
          VerificationBadges(property: p, onTapVerification: _showVerificationDetails),
          FairPriceIndicator(property: p),
          if (p.riskFlags.isNotEmpty) ...[
            const SizedBox(height: 16),
            ListingCautionCard(riskFlags: p.riskFlags),
          ],
          const SizedBox(height: 24),
          QuickStatsRow(property: p),
        ],
      ),

      // Section 2: Amenities, Cost, Description
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          SectionHeader(l10n.propertyDetailSectionAmenities),
          const SizedBox(height: 14),
          AmenitiesSection(property: p),

          const SizedBox(height: 28),
          MoveInCostCalculatorCard(property: p),

          const SizedBox(height: 28),
          MarketPriceIndexCard(property: p),

          const SizedBox(height: 28),
          InspectionActionCard(property: p),

          if (p.description.trim().isNotEmpty) ...[
            const SizedBox(height: 28),
            SectionHeader(l10n.propertyDetailSectionAbout),
            const SizedBox(height: 10),
            Text(p.description, style: TextStyle(color: AppColors.grey300, fontSize: 15, height: 1.6)),
          ],
        ],
      ),

      // Section 3: Location
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          SectionHeader(
            l10n.propertyDetailSectionLocation,
            trailing: TextButton.icon(
              onPressed: _navigateToMap,
              icon: const Icon(Icons.fullscreen, color: AppColors.white, size: 18),
              label: Text(l10n.propertyDetailFullscreen, style: const TextStyle(color: AppColors.white, fontSize: 13, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 10),
          _buildMapPreview(p),

          if (p.nearbyFacilities.isNotEmpty) ...[
            const SizedBox(height: 24),
            SectionHeader(l10n.nearbyFacilitiesSectionTitle),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final facility in p.nearbyFacilities)
                  NearbyFacilityChip(facility: facility),
              ],
            ),
          ],
        ],
      ),

      // Section 4: Host Info
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          SectionHeader(l10n.propertyDetailSectionHost),
          const SizedBox(height: 12),
          TrustVerificationCard(property: p),

          const SizedBox(height: 16),
          DualContactCard(property: p),

          const SizedBox(height: 16),
          FreeViewingsBanner(controller: _controller),

          const SizedBox(height: 24),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              if (_controller.communityCheckEligible && !_controller.communityCheckSubmitted) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 20),
                  child: CommunityCheckPrompt(
                    onConfirm: () => CommunityCheckSheet.show(context, _controller),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          Center(
            child: TextButton.icon(
              onPressed: () => ReportSheet.show(context, _controller),
              icon: const Icon(Icons.flag_outlined, color: AppColors.grey500, size: 16),
              label: Text(l10n.propertyDetailReportListing, style: const TextStyle(color: AppColors.textTertiary, fontSize: 13)),
            ),
          ),
        ],
      ),
      
      // Section 5: Similar Listings
      if (_similarListings.isNotEmpty)
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 32),
            SectionHeader(l10n.propertyDetailSectionSimilar),
            const SizedBox(height: 12),
            SizedBox(
              height: 280,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: _similarListings.length,
                itemBuilder: (context, index) {
                  final similarProp = _similarListings[index];
                  return SizedBox(
                    width: 280,
                    child: PropertyCard(
                      key: ValueKey(similarProp.id ?? identityHashCode(similarProp)),
                      property: similarProp,
                      heroTag: similarProp.id != null ? 'property-image-${similarProp.id}' : null,
                      margin: const EdgeInsets.only(right: 16),
                      compact: true,
                    ),
                  );
                },
              ),
            ),
          ],
        ),

      // Bottom padding
      const SizedBox(height: 100),
    ];
  }

  Widget _buildMapPreview(Property p) {
    final l10n = AppLocalizations.of(context)!;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 200,
        decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(20)),
        child: Stack(
          children: [
            // The preview is decorative and non-interactive (every gesture is
            // off), so it is hidden from screen readers. MapPreviewTapTarget is
            // the one labelled control that opens the full-screen map.
            ExcludeSemantics(
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: p.latitude != null && p.longitude != null
                      ? LatLng(p.latitude!, p.longitude!)
                      : AppConfig.defaultMapCenter,
                  zoom: 14,
                ),
                // No custom style: Google's own colors/icons/labels.
                buildingsEnabled: true,
                zoomControlsEnabled: false,
                myLocationButtonEnabled: false,
                scrollGesturesEnabled: false,
                zoomGesturesEnabled: false,
                tiltGesturesEnabled: false,
                rotateGesturesEnabled: false,
                markers: {
                  Marker(
                    markerId: MarkerId('detail_prop_${p.id}'),
                    position: p.latitude != null && p.longitude != null
                        ? LatLng(p.latitude!, p.longitude!)
                        : AppConfig.defaultMapCenter,
                  ),
                },
              ),
            ),
            Positioned.fill(child: MapPreviewTapTarget(onTap: _navigateToMap)),
            Positioned(
              bottom: 12,
              right: 12,
              // Purely visual: the tap target above already names the action.
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.touch_app, color: AppColors.white, size: 14),
                      const SizedBox(width: 6),
                      Text(l10n.propertyDetailMapExploreHint, style: const TextStyle(color: AppColors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
