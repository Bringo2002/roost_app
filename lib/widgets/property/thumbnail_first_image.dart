import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:roost_app/widgets/property/photo_thumbnail_url.dart';

/// A listing photo shown from its card-size copy, which is a fraction of the
/// original's download size, falling back to the original when the copy cannot
/// be loaded (a photo the backend has not made a copy of yet).
///
/// Use it wherever a photo is shown at card size or smaller. The full-size
/// photo views keep loading the original.
class ThumbnailFirstImage extends StatelessWidget {
  const ThumbnailFirstImage({
    super.key,
    required this.url,
    required this.memCacheWidth,
    required this.fadeInDuration,
    this.placeholder,
    this.errorWidget,
  });

  /// The original photo's URL; the copy's URL is derived from it.
  final String url;

  /// Decode width, see `propertyPhotoMemCacheWidth`.
  final int memCacheWidth;
  final Duration fadeInDuration;
  final PlaceholderWidgetBuilder? placeholder;

  /// Shown, with the original's URL, only when the original fails too.
  final LoadingErrorWidgetBuilder? errorWidget;

  CachedNetworkImage _image(String imageUrl, {LoadingErrorWidgetBuilder? onError}) {
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: BoxFit.cover,
      memCacheWidth: memCacheWidth,
      fadeInDuration: fadeInDuration,
      placeholder: placeholder,
      errorWidget: onError,
    );
  }

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = photoThumbnailUrl(url);
    if (thumbnailUrl == url) return _image(url, onError: errorWidget);
    return _image(
      thumbnailUrl,
      onError: (context, failedUrl, error) => _image(url, onError: errorWidget),
    );
  }
}
