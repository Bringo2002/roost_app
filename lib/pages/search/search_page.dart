import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:roost_app/models/place.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/country_service.dart';
import 'package:roost_app/services/location_service.dart';
import 'package:roost_app/services/listing_event_service.dart';
import 'package:roost_app/services/search_destination_service.dart';
import 'package:roost_app/services/search_intent_api_service.dart';
import 'package:roost_app/utils/feed_diagnostics.dart';
import 'package:roost_app/utils/property_sorter.dart';
import 'package:roost_app/utils/search_area.dart';
import 'package:roost_app/utils/search_sort_params.dart';
import 'package:roost_app/utils/property_search.dart';
import 'package:roost_app/utils/search_request.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/common/roost_search_bar.dart';
import 'package:roost_app/widgets/property/property_card.dart';
import 'package:roost_app/widgets/search/destination_bar.dart';
import 'package:roost_app/widgets/search/destination_picker_sheet.dart';
import 'package:roost_app/widgets/search/quick_filter_pill.dart';
import 'package:roost_app/widgets/search/sort_picker.dart';
import 'package:roost_app/services/favorites_service.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/widgets/common/impression_tracker.dart';

/// Friendly display labels for the canonical backend house-type values,
/// so filter chips read naturally instead of showing raw codes like
/// 'BEDSITTER' or '1BR' -- matching still happens on the canonical value.
const Map<String, String> _houseTypeLabels = {
  'All': 'All',
  'BEDSITTER': 'Bedsitter',
  'STUDIO': 'Studio',
  '1BR': '1 Bedroom',
  '2BR': '2 Bedroom',
  '3BR+': '3 Bedroom+',
};

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  List<Property> _allProperties = [];
  List<Property> _results = [];
  bool _loading = true;
  bool _loadError = false;
  bool _loadingMore = false;
  bool _aiSearchLoading = false;
  bool _hasMore = true;
  int _nextPage = 0;
  static const int _pageSize = 20;
  final _scrollController = ScrollController();
  final _searchCtrl = TextEditingController();
  final _searchFocusNode = FocusNode();

  bool _isHeaderVisible = true;
  double _lastScrollOffset = 0;
  final Set<int> _favoriteIds = {};

  /// Incremented on every fresh (non-pagination) fetch. Responses whose
  /// generation doesn't match the current value are discarded, preventing
  /// stale results from a slower earlier request from overwriting newer
  /// data. See Phase Five concurrency requirements.
  int _fetchGeneration = 0;

  /// The latest fresh (non-pagination) fetch, so a submit can wait for it.
  Future<void>? _freshFetch;

  /// Incremented on every submit; an older submit stops when it changes.
  int _submitGeneration = 0;

  /// True while a location-change or manual refresh is loading in the
  /// background with previous results still visible. Drives the subtle
  /// inline refresh indicator instead of a full-screen loading state.
  bool _isRefreshing = false;

  // Active Filter state
  String _houseType = 'All';
  int _bedrooms = 0;
  late RangeValues _priceRange;

  bool _furnished = false;
  bool _parking = false;
  bool _wifi = false;
  bool _water = false;
  bool _security = false;
  bool _balcony = false;
  bool _petFriendly = false;
  bool _verifiedOnly = false;
  bool _docVerifiedOnly = false;
  bool _gpsVerifiedOnly = false;
  SearchSort _sort = SearchSort.nearest;

  Position? _userPosition;
  String? _userNeighborhood;

  /// The place the user chose to search in, or null to search around them.
  /// Saved on the device (SearchDestinationService) and changed only by the
  /// user, never by a GPS fix.
  Place? _destination;

  /// The position this search is about: the chosen destination if there is
  /// one, else the user's location. The request, the nearest-first order and
  /// the distance on each listing all read it from here.
  SearchArea? get _searchArea => resolveSearchArea(
    destination: _destination,
    gpsLatitude: _userPosition?.latitude,
    gpsLongitude: _userPosition?.longitude,
  );
  Timer? _debounceTimer;

  // The normalized search text of the latest fresh request, and of the one the
  // results on screen were fetched with. A next page repeats the second.
  String _requestedSearch = '';
  String _serverSearch = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final config = CountryService.config;
    _priceRange = RangeValues(config.priceMin, config.priceMax);
    _initData();
    _searchCtrl.addListener(_onSearchChanged);
    _scrollController.addListener(_onScroll);
    _searchFocusNode.addListener(_onSearchFocusChanged);
  }

  Future<void> _initData() async {
    // Fire favorites fetch concurrently with location — neither blocks
    // the other, and whichever finishes first updates its own state.
    unawaited(FavoritesService.getFavoriteIds().then((favIds) {
      if (mounted) setState(() => _favoriteIds.addAll(favIds));
    }));

    // Try to get location first (with timeout) so we can send lat/lng
    // in the very first fetch, avoiding the old pattern of fetching
    // without location then immediately re-fetching with it.
    final trace = FeedDiagnostics.startRefresh(
      FeedRefreshType.coldStart,
      feedName: 'search',
    );
    // The saved destination decides what the very first fetch searches, so
    // it is read before anything else.
    final destination = await SearchDestinationService.load();
    if (!mounted) return;
    if (destination != null) {
      setState(() => _destination = destination);
      // The search is about the chosen place, so it need not wait for a GPS
      // fix. Location still loads afterwards, for "near you" if they go back.
      trace.markFeedTriggered();
      unawaited(_loadUserLocation());
      await _fetchFiltered(trace: trace);
      trace.finish();
      return;
    }
    final position = await LocationService.getCurrentPosition().timeout(
      const Duration(seconds: 3),
      onTimeout: () => null,
    );
    if (!mounted) return;

    if (position != null) {
      trace.markLocationAcquired();
      setState(() => _userPosition = position);
      // Kick off geocode in parallel — don't block the feed fetch.
      unawaited(_resolveNeighborhood(position));
    }

    // Single fetch with whatever location is available (or none).
    trace.markFeedTriggered();
    await _fetchFiltered(trace: trace);
    trace.finish();
  }

  // _favoriteIds was already being loaded but never actually wired to the
  // results list's PropertyCard -- lost in an earlier revert alongside
  // unrelated results-list layout changes it got bundled with.
  Future<void> _toggleFavorite(int id) async {
    try {
      await FavoritesService.toggle(id);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.favoriteUpdateFailed)),
      );
      return;
    }
    final favIds = await FavoritesService.getFavoriteIds();
    if (!mounted) return;
    setState(() {
      _favoriteIds
        ..clear()
        ..addAll(favIds);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.removeListener(_onSearchChanged);
    _searchCtrl.dispose();
    _searchFocusNode.removeListener(_onSearchFocusChanged);
    _searchFocusNode.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  /// Re-checks location when the app resumes from background. Only
  /// triggers a feed refresh if the user moved significantly (500m+)
  /// and the last position is stale (>2 minutes old).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    final old = _userPosition;
    if (old != null && LocationService.isPositionFresh(old)) return;
    _loadUserLocation();
  }

  void _onSearchFocusChanged() {
    if (_searchFocusNode.hasFocus && !_isHeaderVisible) {
      setState(() => _isHeaderVisible = true);
    }
  }

  /// Fires a page fetch once the user scrolls near the bottom of the
  /// list, and handles scroll-directional header hide/show behavior.
  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final currentOffset = pos.pixels;

    if (_searchFocusNode.hasFocus || currentOffset <= 0) {
      if (!_isHeaderVisible) {
        setState(() => _isHeaderVisible = true);
      }
    } else {
      final delta = currentOffset - _lastScrollOffset;
      if (delta > 10 && _isHeaderVisible) {
        setState(() => _isHeaderVisible = false);
      } else if (delta < -10 && !_isHeaderVisible) {
        setState(() => _isHeaderVisible = true);
      }
    }
    _lastScrollOffset = currentOffset;

    if (!_hasMore || _loadingMore || _loading) return;
    if (pos.pixels >= pos.maxScrollExtent - 400) {
      _fetchFiltered(loadMore: true);
    }
  }

  void _onSearchChanged() {
    _debounceTimer?.cancel();
    _debounceTimer =
        Timer(const Duration(milliseconds: 300), _searchTextChanged);
  }

  String get _currentSearch => normalizeSearchText(_searchCtrl.text);

  /// True when the results on screen carry the server's text ranking, so the
  /// client must not re-sort them.
  bool get _serverRanked =>
      PropertySearch.parse(_serverSearch).remainingText.isNotEmpty;

  /// The search text changed: ask the server again, since it ranks the matches
  /// and can reach listings outside the browsing area. The same text as the
  /// last request starts nothing new; only client-side constraints are
  /// re-applied.
  void _searchTextChanged() {
    if (_currentSearch != _requestedSearch) {
      _fetchFiltered();
    } else {
      _applyClientSideFilters();
    }
  }

  /// Checks for a new location and refreshes the feed only if the user
  /// has moved significantly (past the movement threshold). Geocode runs
  /// in parallel with the feed fetch rather than blocking it.
  Future<void> _loadUserLocation() async {
    final position = await LocationService.getCurrentPosition();
    if (!mounted || position == null) return;

    // Skip re-fetch if the user hasn't moved enough to matter.
    if (!LocationService.hasMovedSignificantly(_userPosition, position)) {
      return;
    }

    if (_destination != null) {
      // The search is about the place the user chose, so where the phone is
      // does not change it. Just remember the fix, for going back to it.
      setState(() => _userPosition = position);
      unawaited(_resolveNeighborhood(position));
      return;
    }

    final trace = FeedDiagnostics.startRefresh(
      FeedRefreshType.locationChange,
      feedName: 'search',
    );
    trace.markLocationAcquired();

    setState(() => _userPosition = position);

    // Geocode in parallel — the feed only needs lat/lng, not the
    // neighborhood name. The neighborhood updates the search hint
    // asynchronously whenever it resolves.
    unawaited(_resolveNeighborhood(position));

    trace.markFeedTriggered();
    // The position decides which listings are searched (every order is
    // bounded to the area around it) and, for nearest-first, their order.
    // Whatever is loaded was fetched without it, so refetch from page 0
    // rather than re-sorting client-side, so the results and the page
    // boundaries match what the server returns for this position.
    await _fetchFiltered(trace: trace);
    trace.finish();
  }

  /// Opens the destination picker and applies what the user chose: a place to
  /// search in, or back to searching around them. The choice is saved first,
  /// so it is still there after a restart.
  Future<void> _chooseDestination() async {
    final choice = await showDestinationPicker(
      context,
      hasDestination: _destination != null,
    );
    if (choice == null || !mounted) return;
    final place = choice.place;
    if (place == null) {
      await SearchDestinationService.clear();
    } else {
      await SearchDestinationService.save(place);
    }
    if (!mounted) return;
    setState(() => _destination = place);
    // The list is about to be replaced by a different area's listings.
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
    await _fetchFiltered();
  }

  /// Resolves the neighborhood name in the background. Updates the search
  /// hint placeholder when it finishes — never blocks the feed fetch.
  Future<void> _resolveNeighborhood(Position position) async {
    final neighborhood = await LocationService.getNeighborhoodName(position);
    if (!mounted) return;
    setState(() => _userNeighborhood = neighborhood);
  }

  /// Distance from the search position (the chosen place, else the user) to
  /// [p] in km, or null if either it or the property's coordinates are unknown. Never falls back
  /// to a default coordinate -- an unknown distance stays unknown rather
  /// than being sorted as if the property were at (0, 0).
  double? _distanceKmTo(Property p) {
    final area = _searchArea;
    final lat = p.latitude;
    final lng = p.longitude;
    if (area == null || lat == null || lng == null) return null;
    return LocationService.distanceKm(area.latitude, area.longitude, lat, lng);
  }

  Future<void> _loadProperties() async {
    final trace = FeedDiagnostics.startRefresh(
      FeedRefreshType.manualRefresh,
      feedName: 'search',
    );
    trace.markFeedTriggered();
    await _fetchFiltered(trace: trace);
    trace.finish();
  }

  /// Builds the query string for GET /api/properties/filter from the
  /// filter sheet's own state, plus pagination and (when relevant)
  /// device location. [search] is the normalized search-box text: its price,
  /// house type and furnishing move into the typed parameters and the place
  /// words go as `q` (see searchFilterParams). The server matches, ranks and
  /// tolerates close typos; this client adds no second fuzzy pass.
  String _buildFilterQuery(int page, String search) {
    final params = <String, String>{};

    final config = CountryService.config;
    params.addAll(searchFilterParams(
      search,
      houseType: _houseType,
      bedrooms: _bedrooms,
      minPrice: _priceRange.start > config.priceMin ? _priceRange.start : null,
      maxPrice: _priceRange.end < config.priceMax ? _priceRange.end : null,
      furnished: _furnished,
    ));

    if (_parking) params['parking'] = 'true';
    if (_wifi) params['wifi'] = 'true';
    if (_water) params['water'] = 'true';
    if (_security) params['security'] = 'true';
    if (_verifiedOnly) params['verified'] = 'true';

    params['page'] = '$page';
    params['size'] = '$_pageSize';

    // Ask the server for exactly the order that's being displayed, so
    // page boundaries stay "the next chunk of what's on screen": nearest
    // first by default, or the order chosen in the filter sheet. The
    // position goes with every order, to bound the area searched. See
    // searchSortParams.
    final area = _searchArea;
    params.addAll(
      searchSortParams(_sort, lat: area?.latitude, lng: area?.longitude),
    );

    return params.entries
        .map((e) => '${e.key}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
  }

  /// Fetches from the server with the filter sheet's constraints already
  /// applied, then runs the remaining client-only pass (free-text NLP
  /// matching, balcony/petFriendly, sorting) on the accumulated results.
  ///
  /// [loadMore] fetches the next page and appends; otherwise this is a
  /// fresh search (filters changed, pull-to-refresh, retry, location
  /// resolved) that replaces page 0 outright.
  /// Fetches properties from the server with filter-sheet constraints.
  ///
  /// [loadMore] appends the next page; otherwise replaces from page 0.
  /// [trace] is the optional diagnostic trace for timing instrumentation.
  ///
  /// Uses [_fetchGeneration] to prevent a stale response (from a slower
  /// earlier request) from overwriting results triggered by a newer
  /// location or filter change — the concurrency guard described in
  /// Phase Five of the requirements.
  Future<void> _fetchFiltered({bool loadMore = false, RefreshTrace? trace}) {
    final fetch = _fetchPage(loadMore: loadMore, trace: trace);
    if (!loadMore) _freshFetch = fetch;
    return fetch;
  }

  Future<void> _fetchPage({required bool loadMore, RefreshTrace? trace}) async {
    if (loadMore) {
      // While a fresh fetch is in flight, the next page would belong to the
      // list it is about to replace, and could be appended to the new one.
      if (!_hasMore || _loadingMore || _isRefreshing) return;
      setState(() => _loadingMore = true);
    } else {
      // Fresh fetch: increment generation so in-flight older requests
      // are ignored when they return.
      _fetchGeneration++;
      // Show previous results with a subtle refresh indicator instead
      // of a full-screen loading state — unless this is the very first
      // load (no results to show yet).
      setState(() {
        _loadError = false;
        // A next page still in flight belongs to the search being replaced.
        _loadingMore = false;
        _isRefreshing = true;
      });
    }

    final generation = _fetchGeneration;
    final pageToFetch = loadMore ? _nextPage : 0;
    // A next page continues the search that produced the page before it.
    final search = loadMore ? _serverSearch : _currentSearch;
    if (!loadMore) _requestedSearch = search;

    try {
      trace?.markApiRequestSent();
      final query = _buildFilterQuery(pageToFetch, search);
      final jsonList = await ApiService.get('/api/properties/filter?$query');
      final props =
          (jsonList as List).map((j) => Property.fromJson(j)).toList();
      trace?.markApiResponseReceived(itemCount: props.length);

      if (!mounted) return;

      // Stale-response guard: if a newer fetch was started while this
      // one was in flight, discard these results — they belong to an
      // older query, location or filter state. A next page counts too: it
      // continues a search that a fresh fetch has since replaced.
      if (generation != _fetchGeneration) return;

      // Listings can be added between two page requests, which shifts what
      // the next page starts with; keep each listing once.
      final onScreen = {for (final p in _allProperties) p.id};
      setState(() {
        _allProperties = loadMore
            ? [
                ..._allProperties,
                ...props.where((p) => !onScreen.contains(p.id)),
              ]
            : props;
        _serverSearch = search;
        _hasMore = props.length == _pageSize;
        _nextPage = pageToFetch + 1;
        _loading = false;
        _loadingMore = false;
        _isRefreshing = false;
      });
      _applyClientSideFilters(trace: trace);
    } catch (_) {
      if (!mounted) return;
      // Don't overwrite state if a newer generation is already active.
      if (generation != _fetchGeneration) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _isRefreshing = false;
        // A failed "load more" leaves existing results on screen; only
        // a failed initial load shows the full-page error state.
        if (!loadMore) _loadError = true;
      });
    }
  }

  /// Client-only pass over the already server-filtered [_allProperties]:
  /// free-text NLP matching (the backend has no text search), balcony and
  /// pet-friendly (not supported by /api/properties/filter), and sorting
  /// (the backend doesn't sort). Everything else -- house type, bedrooms,
  /// price, furnished/parking/wifi/water/security, verified -- was already
  /// applied server-side by _fetchFiltered before this runs.
  /// Called when the user explicitly submits a search (not on every
  /// keystroke -- see the debounced _onSearchChanged for that). The keyword
  /// search always runs first. The server-side Gemini parser is asked only
  /// when the local parser found nothing structured AND the keyword search
  /// returned no listings, so a place name that matches is never sent to it
  /// or rewritten.
  Future<void> _onSearchSubmitted() async {
    _debounceTimer?.cancel();
    final submit = ++_submitGeneration;
    final query = _searchCtrl.text.trim();
    setState(() => _aiSearchLoading = false);
    _searchTextChanged();
    if (query.isEmpty || PropertySearch.parse(query).hasStructuredIntent) return;

    await _freshFetch;
    bool superseded() =>
        !mounted ||
        submit != _submitGeneration ||
        _searchCtrl.text.trim() != query;
    // A failed or replaced request leaves _serverSearch on older text.
    if (superseded() ||
        _serverSearch != _currentSearch ||
        _allProperties.isNotEmpty) {
      return;
    }

    setState(() => _aiSearchLoading = true);
    final aiIntent = await SearchIntentApiService.parseIntent(query);
    if (superseded()) {
      if (mounted && submit == _submitGeneration) {
        setState(() => _aiSearchLoading = false);
      }
      return;
    }

    if (aiIntent == null || !aiIntent.hasAnything) {
      // Rate-limited, unavailable, or nothing extracted: keep the typed text.
      setState(() => _aiSearchLoading = false);
      return;
    }

    setState(() {
      _aiSearchLoading = false;
      if (aiIntent.minPrice != null) {
        _priceRange = RangeValues(aiIntent.minPrice!, _priceRange.end);
      }
      if (aiIntent.maxPrice != null) {
        _priceRange = RangeValues(_priceRange.start, aiIntent.maxPrice!);
      }
      if (aiIntent.houseType != null) _houseType = aiIntent.houseType!;
      if (aiIntent.furnished) _furnished = true;
      if (aiIntent.parking) _parking = true;
      if (aiIntent.wifi) _wifi = true;
      if (aiIntent.water) _water = true;
      if (aiIntent.security) _security = true;
      if (aiIntent.verifiedOnly) _verifiedOnly = true;

      // Whatever's left after extracting structured filters becomes
      // the free-text query -- the original mixed-language input
      // (e.g. "nyumba ya bedsitter kilimani chini ya elfu ishirini")
      // wouldn't usefully substring-match against title/location, but
      // "kilimani" on its own does.
      final remaining = [aiIntent.locationHint, aiIntent.remainingKeywords]
          .where((s) => s != null && s.isNotEmpty)
          .join(' ');
      _searchCtrl.text = remaining;
    });

    // Price/amenity/house-type filters are server-side params -- a
    // fresh fetch is needed to actually narrow _allProperties, not
    // just a client-side re-check of what's already loaded.
    _fetchFiltered();
  }

  void _applyClientSideFilters({RefreshTrace? trace}) {
    final intent = PropertySearch.parse(_searchCtrl.text.trim());
    // Results fetched with these same words were already matched (and ranked)
    // by the server; only a fetch still in flight leaves them to the local check.
    final serverMatchedText = _serverSearch == _currentSearch;

    setState(() {
      _results = _allProperties.where((p) {
        // Free text (every word must match somewhere in the listing) plus
        // whatever structured constraints it contained ("studio under
        // 20k", "unfurnished", "pool") -- additional constraints on top
        // of whatever the filter sheet already narrowed server-side, not
        // a replacement for it. See PropertySearch for the rules.
        final matchesSearch = PropertySearch.matches(
          p,
          intent,
          serverMatchedText: serverMatchedText,
        );

        final matchesBalcony = !_balcony || p.balcony;
        final matchesPetFriendly = !_petFriendly || p.petFriendly;
        final matchesVerified = !_verifiedOnly || p.verified;
        final matchesDocVerified = !_docVerifiedOnly || p.documentVerified;
        final matchesGpsVerified = !_gpsVerifiedOnly || p.gpsVerified;

        return matchesSearch &&
            matchesBalcony &&
            matchesPetFriendly &&
            matchesVerified &&
            matchesDocVerified &&
            matchesGpsVerified;
      }).toList();

      _sortResults();
    });

    trace?.markFilterSortComplete(resultCount: _results.length);
    trace?.markStatePublished();

    // Balcony/petFriendly/free-text are client-only filters (the backend
    // doesn't know about them), so a narrow match can leave too little on
    // screen to ever trigger _onScroll's pixel-based check -- there's
    // nothing to scroll if the filtered list doesn't fill the viewport.
    // Keep pulling pages until either the screen has enough to scroll or
    // the server runs out of results.
    if (_results.length < _pageSize && _hasMore && !_loadingMore && !_loading) {
      _fetchFiltered(loadMore: true);
    }
  }

  void _sortResults() {
    _results = PropertySorter.sort(
      _results,
      userLat: _searchArea?.latitude,
      userLng: _searchArea?.longitude,
      prefHouseType: _houseType,
      // Any explicit order, or a text query (ranked by relevance, then
      // distance): the server's order IS the display order.
      keepGivenOrder: _sort != SearchSort.nearest || _serverRanked,
    );
  }

  /// Resets all filters to their defaults, deriving the price range from
  /// the current country's actual configured bounds rather than a
  /// hardcoded range that only made sense for one currency.
  void _resetFilters() {
    setState(() {
      _houseType = 'All';
      _bedrooms = 0;
      _priceRange = RangeValues(
          CountryService.config.priceMin, CountryService.config.priceMax);
      _furnished = false;
      _parking = false;
      _wifi = false;
      _water = false;
      _security = false;
      _balcony = false;
      _petFriendly = false;
      _verifiedOnly = false;
      _docVerifiedOnly = false;
      _gpsVerifiedOnly = false;
      _sort = SearchSort.nearest;
    });
    _fetchFiltered();
  }

  /// Number of filters currently set away from their defaults. Drives the
  /// badge on the filter button so it's clear at a glance whether a
  /// search is being narrowed, even after the sheet is closed.
  int get _activeFilterCount {
    final config = CountryService.config;
    int count = 0;
    if (_houseType != 'All') count++;
    if (_bedrooms != 0) count++;
    if (_priceRange.start != config.priceMin ||
        _priceRange.end != config.priceMax) {
      count++;
    }
    if (_furnished) count++;
    if (_parking) count++;
    if (_wifi) count++;
    if (_water) count++;
    if (_security) count++;
    if (_balcony) count++;
    if (_petFriendly) count++;
    if (_verifiedOnly) count++;
    if (_docVerifiedOnly) count++;
    if (_gpsVerifiedOnly) count++;
    if (_sort != SearchSort.nearest) count++;
    return count;
  }

  Widget _buildVerificationQuickFiltersRow() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            QuickFilterPill(
              assetPath: 'assets/quick_filters/all_rentals.png',
              label: 'All Rentals',
              selected:
                  !_verifiedOnly && !_docVerifiedOnly && !_gpsVerifiedOnly,
              onTap: () {
                setState(() {
                  _verifiedOnly = false;
                  _docVerifiedOnly = false;
                  _gpsVerifiedOnly = false;
                });
                _applyClientSideFilters();
              },
            ),
            const SizedBox(width: 10),
            QuickFilterPill(
              assetPath: 'assets/quick_filters/verified.png',
              label: 'Verified',
              selected: _verifiedOnly,
              onTap: () {
                setState(() => _verifiedOnly = !_verifiedOnly);
                _fetchFiltered();
              },
            ),
            const SizedBox(width: 10),
            QuickFilterPill(
              assetPath: 'assets/quick_filters/doc_proof.png',
              label: 'Doc Proof',
              selected: _docVerifiedOnly,
              onTap: () {
                setState(() => _docVerifiedOnly = !_docVerifiedOnly);
                _applyClientSideFilters();
              },
            ),
            const SizedBox(width: 10),
            QuickFilterPill(
              assetPath: 'assets/quick_filters/gps_confirmed.png',
              label: 'GPS Confirmed',
              selected: _gpsVerifiedOnly,
              onTap: () {
                setState(() => _gpsVerifiedOnly = !_gpsVerifiedOnly);
                _applyClientSideFilters();
              },
            ),
          ],
        ),
      ),
    );
  }


  void _showFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surfaceContainer,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filter Rentals',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold),
                          ),
                          TextButton(
                            onPressed: () {
                              _resetFilters();
                              setSheetState(() {});
                            },
                            child: const Text('Reset',
                                style: TextStyle(color: Colors.grey)),
                          ),
                        ],
                      ),
                      const Divider(color: AppColors.surfaceContainerHigh),
                      const SizedBox(height: 12),

                      // House Type
                      const Text('House Type',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            'All',
                            'BEDSITTER',
                            'STUDIO',
                            '1BR',
                            '2BR',
                            '3BR+'
                          ].map((type) {
                            final selected = _houseType == type;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(
                                  _houseTypeLabels[type] ?? type,
                                  style: TextStyle(
                                    color:
                                        selected ? Colors.black : Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                selected: selected,
                                selectedColor: Colors.white,
                                backgroundColor: Colors.black,
                                onSelected: (_) =>
                                    setSheetState(() => _houseType = type),
                              ),
                            );
                          }).toList(),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Bedrooms
                      const Text('Bedrooms',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      Row(
                        children: [0, 1, 2, 3, 4].map((count) {
                          final selected = _bedrooms == count;
                          final label = count == 0 ? 'Any' : '$count+';
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                label,
                                style: TextStyle(
                                  color: selected ? Colors.black : Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                              selected: selected,
                              selectedColor: Colors.white,
                              backgroundColor: Colors.black,
                              onSelected: (_) =>
                                  setSheetState(() => _bedrooms = count),
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 20),

                      // Price Range
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Price Range',
                              style: TextStyle(
                                  color: Colors.grey,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold)),
                          Text(
                            '${CountryService.price(_priceRange.start)} - ${CountryService.price(_priceRange.end)}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13),
                          ),
                        ],
                      ),
                      RangeSlider(
                        values: _priceRange,
                        min: CountryService.config.priceMin,
                        max: CountryService.config.priceMax,
                        divisions: CountryService.config.priceDivisions,
                        activeColor: Colors.white,
                        inactiveColor: Colors.grey[800],
                        onChanged: (vals) =>
                            setSheetState(() => _priceRange = vals),
                      ),

                      const SizedBox(height: 16),

                      // Amenities
                      const Text('Amenities',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilterChip(
                            label: const Text('Furnished'),
                            selected: _furnished,
                            selectedColor: Colors.white,
                            onSelected: (val) =>
                                setSheetState(() => _furnished = val),
                          ),
                          FilterChip(
                            label: const Text('Parking'),
                            selected: _parking,
                            selectedColor: Colors.white,
                            onSelected: (val) =>
                                setSheetState(() => _parking = val),
                          ),
                          FilterChip(
                            label: const Text('WiFi'),
                            selected: _wifi,
                            selectedColor: Colors.white,
                            onSelected: (val) =>
                                setSheetState(() => _wifi = val),
                          ),
                          FilterChip(
                            label: const Text('Water 24/7'),
                            selected: _water,
                            selectedColor: Colors.white,
                            onSelected: (val) =>
                                setSheetState(() => _water = val),
                          ),
                          FilterChip(
                            label: const Text('Security'),
                            selected: _security,
                            selectedColor: Colors.white,
                            onSelected: (val) =>
                                setSheetState(() => _security = val),
                          ),
                          FilterChip(
                            label: const Text('Balcony'),
                            selected: _balcony,
                            selectedColor: Colors.white,
                            onSelected: (val) =>
                                setSheetState(() => _balcony = val),
                          ),
                          FilterChip(
                            label: const Text('Pet Friendly'),
                            selected: _petFriendly,
                            selectedColor: Colors.white,
                            onSelected: (val) =>
                                setSheetState(() => _petFriendly = val),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Verification Level Section
                      const Text('Landlord Verification Level',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      // Tier legend context
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.verified.withAlpha(18),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: AppColors.verified.withAlpha(50)),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('TRUST & VERIFICATION TIERS',
                                style: TextStyle(
                                    color: AppColors.verifiedLight,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1)),
                            SizedBox(height: 6),
                            Row(children: [
                              Text('Tier 1 (🛡️ Phone): ',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                              Expanded(
                                  child: Text('SMS identity confirmed by Roost',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 11)))
                            ]),
                            SizedBox(height: 4),
                            Row(children: [
                              Text('Tier 2 (📍 GPS): ',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                              Expanded(
                                  child: Text(
                                      'Landlord physically verified at property',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 11)))
                            ]),
                            SizedBox(height: 4),
                            Row(children: [
                              Text('Tier 3 (📄 Title Deed): ',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                              Expanded(
                                  child: Text(
                                      'Ownership deed uploaded & admin audited',
                                      style: TextStyle(
                                          color: Colors.white70, fontSize: 11)))
                            ]),
                          ],
                        ),
                      ),
                      SwitchListTile(
                        title: const Text('🛡️ Verified Landlords Only',
                            style:
                                TextStyle(color: Colors.white, fontSize: 14)),
                        subtitle: const Text('Phone identity confirmed',
                            style:
                                TextStyle(color: Colors.white38, fontSize: 11)),
                        value: _verifiedOnly,
                        activeThumbColor: AppColors.verified,
                        onChanged: (val) =>
                            setSheetState(() => _verifiedOnly = val),
                        contentPadding: EdgeInsets.zero,
                      ),
                      SwitchListTile(
                        title: const Text('📄 Title Deed / Utility Verified',
                            style:
                                TextStyle(color: Colors.white, fontSize: 14)),
                        subtitle: const Text(
                            'Ownership document uploaded & admin-approved',
                            style:
                                TextStyle(color: Colors.white38, fontSize: 11)),
                        value: _docVerifiedOnly,
                        activeThumbColor: AppColors.verified,
                        onChanged: (val) =>
                            setSheetState(() => _docVerifiedOnly = val),
                        contentPadding: EdgeInsets.zero,
                      ),
                      SwitchListTile(
                        title: const Text('📍 On-Site GPS Confirmed',
                            style:
                                TextStyle(color: Colors.white, fontSize: 14)),
                        subtitle: const Text(
                            'Landlord physically verified at property location',
                            style:
                                TextStyle(color: Colors.white38, fontSize: 11)),
                        value: _gpsVerifiedOnly,
                        activeThumbColor: AppColors.verified,
                        onChanged: (val) =>
                            setSheetState(() => _gpsVerifiedOnly = val),
                        contentPadding: EdgeInsets.zero,
                      ),

                      const SizedBox(height: 20),

                      // Sort order. Recommended is the server's ranking (quality,
                      // freshness, engagement); every order searches the same area.
                      const Text('Sort by',
                          style: TextStyle(
                              color: Colors.grey,
                              fontSize: 13,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      SortPicker(
                        selected: _sort,
                        hasPosition: _searchArea != null,
                        onChanged: (value) =>
                            setSheetState(() => _sort = value),
                      ),

                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _fetchFiltered();
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                          ),
                          child: const Text('Apply Filters',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Filter button: a real Semantics label (including how many filters are
  /// active, since the count badge is otherwise invisible to a screen
  /// reader) and an InkWell with a 52x52 hit target instead of a bare
  /// GestureDetector.
  Widget _buildFilterButton() {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: const BorderSide(color: AppColors.border),
    );
    final l10n = AppLocalizations.of(context)!;
    final label = _activeFilterCount > 0
        ? l10n.searchFiltersActive(_activeFilterCount)
        : l10n.searchFilters;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: AppColors.surfaceRaised,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: () => _showFilterBottomSheet(context),
          child: SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(Icons.tune, color: AppColors.white),
                if (_activeFilterCount > 0)
                  Positioned(
                    right: 10,
                    top: 10,
                    child: ExcludeSemantics(
                      child: Container(
                        width: 16,
                        height: 16,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                            color: AppColors.white, shape: BoxShape.circle),
                        child: Text(
                          '$_activeFilterCount',
                          style: const TextStyle(
                              color: AppColors.black,
                              fontSize: 10,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.white));
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeInOut,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 200),
                opacity: _isHeaderVisible ? 1.0 : 0.0,
                child: _isHeaderVisible
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: RoostSearchBar(
                              controller: _searchCtrl,
                              focusNode: _searchFocusNode,
                              hintText: CountryService.config
                                  .getDynamicSearchHint(
                                    _destination?.shortName ??
                                        _userNeighborhood,
                                  ),
                              onSubmitted: (_) => _onSearchSubmitted(),
                              onClear: () {
                                _debounceTimer?.cancel();
                                _searchTextChanged();
                              },
                              trailing: _buildFilterButton(),
                            ),
                          ),
                          if (_aiSearchLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16),
                              child: LinearProgressIndicator(
                                minHeight: 2,
                                backgroundColor: AppColors.divider,
                                valueColor:
                                    AlwaysStoppedAnimation(AppColors.white),
                              ),
                            ),
                          _buildVerificationQuickFiltersRow(),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: DestinationBar(
                                      destination: _destination,
                                      hasCurrentLocation: _userPosition != null,
                                      onTap: _chooseDestination,
                                    ),
                                  ),
                                ),
                                TextButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    _resetFilters();
                                  },
                                  child: const Text('Reset',
                                      style: TextStyle(
                                          color: Colors.grey, fontSize: 12)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ),
            // Subtle inline refresh indicator when previous results
            // are still visible during a location-change or manual
            // refresh — avoids the full-screen loading flash.
            if (_isRefreshing)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  backgroundColor: AppColors.divider,
                  valueColor: AlwaysStoppedAnimation(AppColors.white),
                ),
              ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadProperties,
                color: Colors.black,
                backgroundColor: Colors.white,
                child: _loadError
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.6,
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.cloud_off,
                                      color: Colors.grey[700], size: 64),
                                  const SizedBox(height: 16),
                                  const Text("Couldn't load listings",
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 8),
                                  Text('Check your connection and try again',
                                      style: TextStyle(
                                          color: Colors.grey[500],
                                          fontSize: 14)),
                                  const SizedBox(height: 20),
                                  OutlinedButton(
                                    onPressed: _loadProperties,
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      side: const BorderSide(
                                          color: AppColors
                                              .surfaceContainerHighest),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                    ),
                                    child: const Text('Retry'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      )
                    : _results.isEmpty && (_isRefreshing || _loadingMore)
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              SizedBox(height: 120),
                              Center(
                                child: CircularProgressIndicator(
                                    color: AppColors.white),
                              ),
                            ],
                          )
                    : _results.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.6,
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.search_off,
                                          color: Colors.grey[700], size: 64),
                                      const SizedBox(height: 16),
                                      const Text('No properties found',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 8),
                                      Text(
                                          'Try expanding your price range or clearing filters',
                                          style: TextStyle(
                                              color: Colors.grey[500],
                                              fontSize: 14)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _results.length + (_hasMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= _results.length) {
                                return Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 24),
                                  child: Center(
                                    child: _loadingMore
                                        ? const SizedBox(
                                            width: 24,
                                            height: 24,
                                            child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                );
                              }
                              final property = _results[index];
                              final km = _distanceKmTo(property);
                              return ImpressionTracker(
                                propertyId: property.id,
                                source: _sort == SearchSort.recommended
                                    ? ListingEventSource.searchRecommended
                                    : ListingEventSource.search,
                                child: PropertyCard(
                                  key: ValueKey(property.id ??
                                      identityHashCode(property)),
                                  property: property,
                                  heroTag: property.id != null
                                      ? 'property-image-${property.id}'
                                      : null,
                                  distanceLabel: km != null
                                      ? LocationService.formatDistance(km)
                                      : null,
                                  isFavorite: property.id != null &&
                                      _favoriteIds.contains(property.id),
                                  onFavoriteTap: property.id == null
                                      ? null
                                      : () => _toggleFavorite(property.id!),
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
