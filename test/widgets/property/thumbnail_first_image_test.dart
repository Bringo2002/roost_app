import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/widgets/property/property_image.dart';
import 'package:roost_app/widgets/property/thumbnail_first_image.dart';

/// A cache manager that records every URL asked of it and fails each one, like
/// the offline manager in `helpers/offline_images.dart` but able to say what
/// was requested, and in which order.
class _RecordingCacheManager extends Fake implements BaseCacheManager {
  final List<String> requested = [];

  @override
  Stream<FileResponse> getFileStream(
    String url, {
    String? key,
    Map<String, String>? headers,
    bool withProgress = false,
  }) {
    requested.add(url);
    return Stream<FileResponse>.error(Exception('Images are not available in widget tests: $url'));
  }
}

const _original = 'https://photos.example.com/properties/abc.jpg';
const _copy = 'https://photos.example.com/properties/abc_w640.jpg';

void main() {
  late _RecordingCacheManager cache;

  setUp(() {
    cache = _RecordingCacheManager();
    CachedNetworkImageProvider.defaultCacheManager = cache;
  });

  Widget host(Widget child) => MaterialApp(home: Scaffold(body: SizedBox(width: 300, height: 200, child: child)));

  group('ThumbnailFirstImage', () {
    testWidgets('asks for the card-size copy first, then the original when the copy fails', (tester) async {
      await tester.pumpWidget(host(
        const ThumbnailFirstImage(url: _original, memCacheWidth: 600, fadeInDuration: Duration.zero),
      ));
      await tester.pumpAndSettle();

      expect(cache.requested, [_copy, _original]);
    });

    testWidgets('asks only for the original when the photo has no copy', (tester) async {
      const png = 'https://photos.example.com/properties/abc.png';
      await tester.pumpWidget(host(
        const ThumbnailFirstImage(url: png, memCacheWidth: 600, fadeInDuration: Duration.zero),
      ));
      await tester.pumpAndSettle();

      expect(cache.requested, [png]);
    });

    testWidgets('shows the error widget, with the original URL, only when both fail', (tester) async {
      String? failedUrl;
      await tester.pumpWidget(host(
        ThumbnailFirstImage(
          url: _original,
          memCacheWidth: 600,
          fadeInDuration: Duration.zero,
          errorWidget: (context, url, error) {
            failedUrl = url;
            return const Text('no photo');
          },
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('no photo'), findsOneWidget);
      expect(failedUrl, _original);
    });
  });

  group('PropertyImage', () {
    testWidgets('loads the card-size copy of the cover photo, falling back to the original', (tester) async {
      await tester.pumpWidget(host(const PropertyImage(imageUrls: [_original], height: 200, width: 300)));
      await tester.pumpAndSettle();

      expect(cache.requested, [_copy, _original]);
    });
  });
}
