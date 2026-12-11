import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/property/photo_thumbnail_url.dart';
import 'package:roost_app/widgets/property/thumbnail_first_image.dart';
import 'package:shimmer/shimmer.dart';

/// The width, in pixels, that a property photo is decoded at in memory.
///
/// The listing card and the detail page's Hero (the flight shuttle and the
/// first gallery slide's preview) must pass this exact value as
/// `memCacheWidth`. The decoded image is cached per (url, decode size), so any
/// other width is a cache miss: the detail page then has to read and decode
/// the photo again, and shows a black placeholder until it has. [width] is
/// the widget's own width, or [double.infinity] to use the screen width.
int propertyPhotoMemCacheWidth(
  BuildContext context, {
  double width = double.infinity,
}) {
  final dpr = MediaQuery.of(context).devicePixelRatio;
  final logicalWidth = width.isFinite ? width : MediaQuery.of(context).size.width;
  return (logicalWidth * dpr).round();
}

/// Displays a property's image (or swipeable gallery, when more than one
/// URL is provided) with a fade-in placeholder, a graceful error fallback,
/// an optional Hero transition, and optional overlay slots for a favorite
/// button / status badge supplied by the caller.
class PropertyImage extends StatefulWidget {
  const PropertyImage({
    super.key,
    required this.imageUrls,
    this.height = 220,
    this.width = double.infinity,
    this.borderRadius = BorderRadius.zero,
    this.heroTag,
    this.topLeft,
    this.topRight,
  });

  /// All image URLs for this listing, already de-duplicated by the caller.
  /// An empty list renders the fallback state.
  final List<String> imageUrls;
  final double height;
  final double width;
  final BorderRadius borderRadius;

  /// When set, wraps the image in a [Hero] for a shared-element transition
  /// into the property detail page.
  final Object? heroTag;

  final Widget? topLeft;
  final Widget? topRight;

  @override
  State<PropertyImage> createState() => _PropertyImageState();
}

class _PropertyImageState extends State<PropertyImage> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget content = ClipRRect(
      borderRadius: widget.borderRadius,
      child: SizedBox(
        height: widget.height,
        width: widget.width,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _buildGallery(),
            if (widget.imageUrls.length > 1) _buildPageIndicator(),
            if (widget.topLeft != null)
              Positioned(left: 10, top: 10, child: widget.topLeft!),
            if (widget.topRight != null)
              Positioned(right: 10, top: 10, child: widget.topRight!),
          ],
        ),
      ),
    );

    return content;
  }

  Widget _buildGallery() {
    if (widget.imageUrls.isEmpty) return _fallback();

    if (widget.imageUrls.length == 1) {
      return _networkImage(widget.imageUrls.first, isFirst: true);
    }

    return PageView.builder(
      controller: _controller,
      itemCount: widget.imageUrls.length,
      onPageChanged: (i) {
        setState(() => _index = i);
        if (i + 1 < widget.imageUrls.length) {
          // The card-size copy is all the card shows. A photo that has none yet
          // simply is not warmed.
          precacheImage(
            CachedNetworkImageProvider(photoThumbnailUrl(widget.imageUrls[i + 1])),
            context,
            onError: (exception, stackTrace) {},
          );
        }
      },
      itemBuilder: (_, i) =>
          _networkImage(widget.imageUrls[i], isFirst: i == 0),
    );
  }

  Widget _networkImage(String url, {bool isFirst = false}) {
    if (url.trim().isEmpty) return _fallback();

    // Decode at (roughly) the size this image is actually displayed at,
    // not at the source's full resolution -- otherwise every thumbnail in
    // a scrolling list decodes a full-size photo into memory just to draw
    // it at a few dozen logical pixels, which is the exact "unbounded
    // memory allocation" this codebase's image-handling rules warn about.
    //
    // Cap ONE dimension only (width). Passing both memCacheWidth and
    // memCacheHeight makes Flutter decode to exactly that width x height
    // (ResizeImagePolicy.exact), ignoring the photo's own aspect ratio --
    // which squeezes/stretches any photo whose ratio differs from the
    // card's. With only the width set, the height follows the photo's
    // real aspect ratio and BoxFit.cover crops it correctly.
    final cacheWidth =
        propertyPhotoMemCacheWidth(context, width: widget.width);

    Widget image = ThumbnailFirstImage(
      url: url,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 200),
      placeholder: (context, url) => Shimmer.fromColors(
        baseColor: AppColors.grey800,
        highlightColor: AppColors.grey700,
        child: Container(color: AppColors.grey800),
      ),
      errorWidget: (context, url, error) => _fallback(),
    );

    if (isFirst && widget.heroTag != null) {
      // transitionOnUserGestures: Hero flights are skipped during a
      // gesture-driven pop (e.g. the iOS edge-swipe-back) unless BOTH
      // ends opt in -- without this, swiping back from the detail page
      // would just cut, with no photo animation, even though tapping a
      // back button triggers it fine. The matching flag lives on the
      // destination Hero in property_detail_page.dart.
      return Hero(
          tag: widget.heroTag!, transitionOnUserGestures: true, child: image);
    }

    return image;
  }

  Widget _fallback() {
    return Container(
      color: AppColors.surface,
      alignment: Alignment.center,
      child: const Icon(
        Icons.home_outlined,
        color: AppColors.grey600,
        size: 34,
      ),
    );
  }

  Widget _buildPageIndicator() {
    return Positioned(
      bottom: 10,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(widget.imageUrls.length, (i) {
          final active = i == _index;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: active ? 14 : 5,
            height: 5,
            decoration: BoxDecoration(
              color: active ? AppColors.white : AppColors.scrimLight,
              borderRadius: BorderRadius.circular(999),
            ),
          );
        }),
      ),
    );
  }
}
