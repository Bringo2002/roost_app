/// Width, in pixels, of the card-size copy the backend makes of each listing
/// photo. Must match `PhotoThumbnails.CARD_WIDTH` in the backend.
const int kPhotoThumbnailWidth = 640;

const String _suffix = '_w$kPhotoThumbnailWidth';

/// The URL of the card-size copy of the listing photo at [url]:
/// `.../properties/abc.jpg` has `.../properties/abc_w640.jpg`.
///
/// Returns [url] unchanged when it has no such copy: not a JPEG under
/// `properties/`, a URL with a query or fragment, or already a thumbnail. The
/// backend derives the name the same way, so no list response has to carry it.
///
/// A photo uploaded before thumbnails existed has no copy until the backend
/// catches up on it, so a caller must fall back to [url] when the copy fails to
/// load (see `ThumbnailFirstImage`).
String photoThumbnailUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null || !uri.hasScheme || uri.hasQuery || uri.hasFragment) return url;
  if (!uri.path.contains('/properties/')) return url;

  final slash = url.lastIndexOf('/');
  final dot = url.lastIndexOf('.');
  if (dot <= slash + 1) return url;
  final extension = url.substring(dot).toLowerCase();
  if (extension != '.jpg' && extension != '.jpeg') return url;
  if (url.substring(0, dot).endsWith(_suffix)) return url;

  return '${url.substring(0, dot)}$_suffix${url.substring(dot)}';
}
