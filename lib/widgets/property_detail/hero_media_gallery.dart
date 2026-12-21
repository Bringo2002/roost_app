import 'dart:ui';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';
import 'package:video_player/video_player.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/common/full_screen_image_gallery.dart';
import 'package:roost_app/widgets/property_detail/full_screen_video_player.dart';
import 'package:roost_app/widgets/property_detail/glass_icon_button.dart';
import 'package:roost_app/widgets/property/property_image.dart';
import 'package:roost_app/widgets/property/thumbnail_first_image.dart';
import 'package:roost_app/widgets/property_detail/video_labels.dart';

const double kHeroMediaHeight = 340;

/// [Hero] tag shared by the gallery's photo at [photoIndex] and the same photo
/// in the full-screen viewer, so the thumbnail flies into the viewer and back.
///
/// Distinct from the `property-image-<id>` tag the listing card and the detail
/// header share, so the two sets of Heroes can never collide. The separator
/// keeps property 1 / photo 11 apart from property 11 / photo 1.
String propertyPhotoHeroTag(int propertyId, int photoIndex) => 'property-photo-$propertyId-$photoIndex';

/// Creates the controller that plays the property video at [url].
///
/// A seam for tests, which have no video backend to play through.
typedef VideoControllerFactory = VideoPlayerController Function(Uri url);

VideoPlayerController _networkVideoController(Uri url) => VideoPlayerController.networkUrl(url);

/// Index of the video slide among [photoCount] photos.
///
/// The video sits right behind the first photo, so a viewer who swipes once
/// meets it straight away. A listing with a video and no photos has only the
/// video, on slide 0.
int videoSlideIndex(int photoCount) => photoCount == 0 ? 0 : 1;

/// Index of the gallery slide that shows the photo at [photoIndex].
///
/// With a video, the first photo keeps slide 0, the video takes slide 1 and
/// every later photo moves along by one.
int slideIndexForPhoto(int photoIndex, {required bool hasVideo}) =>
    hasVideo && photoIndex > 0 ? photoIndex + 1 : photoIndex;

/// Index of the photo shown on gallery slide [slide], or null when that slide
/// is the video. The inverse of [slideIndexForPhoto].
int? photoIndexForSlide(int slide, {required bool hasVideo, required int photoCount}) {
  if (!hasVideo) return slide;
  final video = videoSlideIndex(photoCount);
  if (slide == video) return null;
  return slide < video ? slide : slide - 1;
}

class HeroMediaGallery extends StatefulWidget {
  const HeroMediaGallery({super.key, required this.property, this.videoControllerFactory = _networkVideoController});

  final Property property;

  /// How the video slide builds its player. Defaults to streaming from the
  /// network; tests pass a fake.
  final VideoControllerFactory videoControllerFactory;

  @override
  State<HeroMediaGallery> createState() => _HeroMediaGalleryState();
}

class _HeroMediaGalleryState extends State<HeroMediaGallery> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  /// Cached, deduplicated photo URLs. Computed once in [initState] and
  /// [didUpdateWidget] instead of every build, avoiding O(n²) `.contains()`
  /// on each swipe rebuild.
  late List<String> _photoUrls;
  late bool _hasVideo;

  @override
  void initState() {
    super.initState();
    _computeMedia();
  }

  @override
  void didUpdateWidget(covariant HeroMediaGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.property != widget.property) {
      _computeMedia();
    }
  }

  void _computeMedia() {
    final seen = <String>{};
    final urls = <String>[];
    final primary = widget.property.imageUrl;
    if (primary != null && primary.isNotEmpty && seen.add(primary)) {
      urls.add(primary);
    }
    for (final url in widget.property.imageUrls) {
      if (url.isNotEmpty && seen.add(url)) {
        urls.add(url);
      }
    }
    _photoUrls = urls;
    _hasVideo = widget.property.hasVideo;
  }

  // Keeps this gallery on the photo the full-screen viewer is showing, so that
  // closing the viewer flies the photo back to its thumbnail. Jumps rather than
  // animates: the viewer covers this page, and an animation still running when
  // the viewer closes would leave the Hero flying toward a moving target.
  void _followViewer(int photoIndex) {
    if (!mounted || !_pageController.hasClients) return;
    _pageController.jumpToPage(slideIndexForPhoto(photoIndex, hasVideo: _hasVideo));
  }

  // Brings the video slide into view. Animates unless the person has asked
  // for reduced motion; the swipe passes the photos in between, which only
  // build and never start the video.
  void _showVideo() {
    if (!_pageController.hasClients) return;
    final target = videoSlideIndex(_photoUrls.length);
    if (MediaQuery.disableAnimationsOf(context)) {
      _pageController.jumpToPage(target);
    } else {
      _pageController.animateToPage(target, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slideCount = _photoUrls.length + (_hasVideo ? 1 : 0);
    final onVideoSlide = _hasVideo && _currentIndex == videoSlideIndex(_photoUrls.length);

    return Stack(
      fit: StackFit.expand,
      children: [
        _buildGallery(_photoUrls, slideCount),
        const _BottomScrim(),
        if (slideCount > 1) _buildDotIndicator(slideCount),
        if (slideCount > 1) _buildPhotoCounter(slideCount),
        // Above the dots and the counter. On the video slide the controls take over.
        if (_hasVideo && !onVideoSlide)
          Positioned(bottom: 64, left: 16, child: _VideoTourPill(onTap: _showVideo)),
      ],
    );
  }

  Widget _buildGallery(List<String> urls, int slideCount) {
    if (slideCount == 0) {
      return Container(
        color: AppColors.surface,
        child: const Center(
          child: Icon(Icons.home_outlined, color: AppColors.grey700, size: 64),
        ),
      );
    }

    return PageView.builder(
      controller: _pageController,
      itemCount: slideCount,
      onPageChanged: (idx) => setState(() => _currentIndex = idx),
      itemBuilder: (context, idx) {
        final photoIdx = photoIndexForSlide(idx, hasVideo: _hasVideo, photoCount: urls.length);
        if (photoIdx == null) {
          return _HeroVideoSlide(
            key: ValueKey(widget.property.videoUrl),
            url: widget.property.videoUrl!,
            active: idx == _currentIndex,
            controllerFactory: widget.videoControllerFactory,
          );
        }
        final l10n = AppLocalizations.of(context)!;
        final propertyId = widget.property.id;
        final thumbnail = _PhotoThumbnail(url: urls[photoIdx]);
        return GestureDetector(
          onTap: () => FullScreenImageGallery.open(
            context,
            urls,
            initialIndex: photoIdx,
            heroTagFor: propertyId == null ? null : (i) => propertyPhotoHeroTag(propertyId, i),
            onPhotoChanged: _followViewer,
          ),
          child: Semantics(
            button: true,
            image: true,
            label: l10n.photoPositionLabel(photoIdx + 1, urls.length),
            hint: l10n.heroGalleryOpenPhotoHint,
            child: propertyId == null
                ? thumbnail
                : Hero(
                    tag: propertyPhotoHeroTag(propertyId, photoIdx),
                    curve: Curves.easeOutCubic,
                    // Needed on both ends for the flight to run on a swipe-back too.
                    transitionOnUserGestures: true,
                    child: thumbnail,
                  ),
          ),
        );
      },
    );
  }

  Widget _buildDotIndicator(int slideCount) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Positioned(
      bottom: 24,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(slideCount, (i) {
          final active = i == _currentIndex;
          return AnimatedContainer(
            duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            margin: const EdgeInsets.symmetric(horizontal: 2.5),
            width: active ? 18 : 6,
            height: 6,
            decoration: BoxDecoration(
              color: active ? AppColors.white : AppColors.scrimLight,
              borderRadius: BorderRadius.circular(999),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildPhotoCounter(int slideCount) {
    return Positioned(
      bottom: 16,
      right: 16,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.glassFill,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.glassBorder),
            ),
            child: Semantics(
              label: AppLocalizations.of(context)!.mediaPositionLabel(_currentIndex + 1, slideCount),
              liveRegion: true,
              excludeSemantics: true,
              child: Text(
                '${_currentIndex + 1} / $slideCount',
                style: const TextStyle(
                  color: AppColors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.0,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Photo thumbnail (extracted from inline method)
// ──────────────────────────────────────────────────────────────────────────────

class _PhotoThumbnail extends StatelessWidget {
  const _PhotoThumbnail({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      // The slide is only as wide as the screen, so decode no more than that
      // rather than the original's full resolution, which can be many times
      // larger. Width only, so the photo keeps its own aspect ratio. The
      // full-screen viewer, which zooms, still loads the original.
      memCacheWidth: propertyPhotoMemCacheWidth(context),
      // Short fades: the defaults (500ms in, 1000ms out) leave the photo area
      // looking empty for a second after the Hero lands.
      fadeInDuration: const Duration(milliseconds: 200),
      fadeOutDuration: const Duration(milliseconds: 200),
      placeholder: (context, url) => _CardSizedPreview(url: url),
      errorWidget: (context, url, error) => Container(
        color: AppColors.surface,
        child: const Icon(Icons.broken_image, color: AppColors.grey500, size: 48),
      ),
    );
  }
}

/// What the photo area shows while the full-size photo loads: the same image
/// the listing card already decoded (same url and decode width, so it comes
/// straight from the in-memory image cache when the user just tapped that
/// card), loaded from the card-size copy of the photo. With nothing cached it
/// falls back to the shimmer, as before.
class _CardSizedPreview extends StatelessWidget {
  const _CardSizedPreview({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return ThumbnailFirstImage(
      url: url,
      memCacheWidth: propertyPhotoMemCacheWidth(context),
      fadeInDuration: Duration.zero,
      placeholder: (context, url) => Shimmer.fromColors(
        baseColor: AppColors.grey800,
        highlightColor: AppColors.grey700,
        child: Container(color: AppColors.black),
      ),
      errorWidget: (context, url, error) => const SizedBox.shrink(),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Bottom scrim overlay
// ──────────────────────────────────────────────────────────────────────────────

class _BottomScrim extends StatelessWidget {
  const _BottomScrim();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppColors.mediaBottomScrimGradient,
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Video tour pill
// ──────────────────────────────────────────────────────────────────────────────

/// The pill that jumps to the video, shown on the photo slides.
class _VideoTourPill extends StatelessWidget {
  const _VideoTourPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: VideoLabels.tour,
      hint: VideoLabels.tourHint,
      onTap: onTap,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: AppColors.glassFill,
            shape: StadiumBorder(side: BorderSide(color: AppColors.glassBorder)),
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: GlassIconButton.size),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.play_circle_outline, color: AppColors.white, size: 20),
                      SizedBox(width: 6),
                      Text(
                        VideoLabels.tour,
                        style: TextStyle(color: AppColors.white, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Video slide
// ──────────────────────────────────────────────────────────────────────────────

/// The video as a gallery slide.
///
/// The player is created only once the slide is [active], and is paused again
/// when the person swipes away, so a listing's video costs no data for anyone
/// who never reaches it. Once ready it shows the first frame as a poster
/// behind a play button; nothing plays until it is tapped. The video plays
/// once and stops on its last frame, where the button turns into a replay.
class _HeroVideoSlide extends StatefulWidget {
  const _HeroVideoSlide({super.key, required this.url, required this.active, required this.controllerFactory});

  final String url;
  final bool active;
  final VideoControllerFactory controllerFactory;

  @override
  State<_HeroVideoSlide> createState() => _HeroVideoSlideState();
}

class _HeroVideoSlideState extends State<_HeroVideoSlide> {
  VideoPlayerController? _controller;
  bool _muted = false;
  bool _failed = false;

  /// Set by a tap on a video that is still loading, so it starts the moment it
  /// is ready.
  bool _playWhenReady = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant _HeroVideoSlide oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      if (_controller == null) _load();
    } else if (!widget.active && oldWidget.active) {
      _playWhenReady = false;
      _controller?.pause();
    }
  }

  void _load() {
    final controller = widget.controllerFactory(Uri.parse(widget.url));
    _controller = controller;
    _failed = false;
    // Plays once: a controller does not loop unless told to.
    controller.addListener(_onValue);
    controller.initialize().then((_) {
      if (!mounted || _controller != controller) return;
      setState(() {});
      if (_playWhenReady && widget.active) controller.play();
    }).catchError((Object _) {
      if (mounted && _controller == controller) setState(() => _failed = true);
    });
  }

  void _onValue() {
    if (mounted) setState(() {});
  }

  /// Starts over with a fresh controller: the first tap on a slide that has not
  /// loaded, or a retry after a failure.
  void _start() {
    _controller?.removeListener(_onValue);
    _controller?.dispose();
    _controller = null;
    _playWhenReady = true;
    setState(_load);
  }

  @override
  void dispose() {
    _controller?.removeListener(_onValue);
    _controller?.dispose();
    super.dispose();
  }

  void _togglePlayback() {
    final controller = _controller;
    if (controller == null) return;
    HapticFeedback.lightImpact();
    if (!controller.value.isInitialized) {
      setState(() => _playWhenReady = !_playWhenReady);
    } else if (controller.value.isPlaying) {
      controller.pause();
    } else {
      // At the end, play() starts over from the beginning.
      controller.play();
    }
  }

  void _toggleMute() {
    HapticFeedback.lightImpact();
    setState(() {
      _muted = !_muted;
      _controller?.setVolume(_muted ? 0 : 1);
    });
  }

  void _openFullScreen() {
    _controller?.pause();
    FullScreenVideoPlayer.open(context, widget.url);
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return Semantics(
        button: true,
        label: VideoLabels.play,
        excludeSemantics: true,
        onTap: _start,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _start,
          child: Container(
            color: AppColors.surface,
            child: const Center(
              child: Icon(Icons.videocam_off_outlined, color: AppColors.grey500, size: 40),
            ),
          ),
        ),
      );
    }

    final controller = _controller;
    final value = controller?.value;
    if (controller == null || value == null || !value.isInitialized) {
      // Not started yet, or still fetching the first frame.
      final loading = controller != null;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: loading ? _togglePlayback : _start,
        child: Container(
          color: AppColors.black,
          child: Center(
            child: loading
                ? const SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.grey400),
                  )
                : const Icon(Icons.play_circle_outline, color: AppColors.grey400, size: 56),
          ),
        ),
      );
    }

    final ended = value.isCompleted;
    final IconData playbackIcon = value.isPlaying
        ? Icons.pause_rounded
        : ended
        ? Icons.replay_rounded
        : Icons.play_arrow_rounded;
    final String playbackLabel = value.isPlaying
        ? VideoLabels.pause
        : ended
        ? VideoLabels.replay
        : VideoLabels.play;

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _togglePlayback,
          child: ExcludeSemantics(
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: value.size.width,
                height: value.size.height,
                child: VideoPlayer(controller),
              ),
            ),
          ),
        ),
        Center(
          child: GlassIconButton(icon: playbackIcon, tooltip: playbackLabel, onTap: _togglePlayback),
        ),
        Positioned(
          bottom: 16,
          left: 16,
          child: GlassIconButton(
            icon: _muted ? Icons.volume_off : Icons.volume_up,
            tooltip: _muted
                ? AppLocalizations.of(context)!.heroGalleryUnmuteVideo
                : AppLocalizations.of(context)!.heroGalleryMuteVideo,
            onTap: _toggleMute,
          ),
        ),
        // Above the dots and the counter, which own the bottom edge.
        Positioned(
          left: 16,
          right: 16,
          bottom: 64,
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  label: VideoLabels.progress,
                  child: VideoProgressIndicator(
                    controller,
                    allowScrubbing: true,
                    colors: VideoProgressColors(
                      playedColor: AppColors.white,
                      bufferedColor: AppColors.white.withValues(alpha: 0.3),
                      backgroundColor: AppColors.white.withValues(alpha: 0.15),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 20),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GlassIconButton(icon: Icons.fullscreen, tooltip: VideoLabels.fullScreen, onTap: _openFullScreen),
            ],
          ),
        ),
      ],
    );
  }
}
