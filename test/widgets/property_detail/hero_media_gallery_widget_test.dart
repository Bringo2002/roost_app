import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/widgets/common/full_screen_image_gallery.dart';
import 'package:roost_app/widgets/property_detail/full_screen_video_player.dart';
import 'package:roost_app/widgets/property_detail/hero_media_gallery.dart';
import 'package:roost_app/widgets/property/property_image.dart';

import '../../helpers/fake_video_controller.dart';
import '../../helpers/offline_images.dart';

const _photoA = 'https://example.test/photo-a.jpg';
const _photoB = 'https://example.test/photo-b.jpg';
const _photoC = 'https://example.test/photo-c.jpg';
const _video = 'https://example.test/tour.mp4';

Property _property({
  int? id = 1,
  String? imageUrl,
  List<String> imageUrls = const [],
  String? videoUrl,
}) {
  return Property(
    id: id,
    title: 'Cozy Bedsitter',
    description: 'A lovely place to call home.',
    location: 'Kilimani, Nairobi',
    price: 25000,
    bedrooms: 1,
    type: 'RENTAL',
    landlordPhone: '+254712345678',
    available: true,
    imageUrl: imageUrl,
    imageUrls: imageUrls,
    videoUrl: videoUrl,
  );
}

/// Pumps the gallery at its real height and settles, so every offline photo
/// has already fallen back to its error placeholder.
///
/// The video slide plays through [video] (a fresh [FakeVideoController] unless
/// given one), since widget tests have no video backend.
Future<void> _pumpGallery(WidgetTester tester, Property property, {VideoControllerFactory? video}) async {
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SizedBox(
          height: kHeroMediaHeight,
          child: HeroMediaGallery(property: property, videoControllerFactory: video ?? (_) => FakeVideoController()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Swipes the pager under [pager] one slide forward and settles.
Future<void> _swipeToNext(WidgetTester tester, Finder pager) async {
  await tester.fling(pager, const Offset(-300, 0), 1000);
  await tester.pumpAndSettle();
}

/// The photo viewer's own pager, as opposed to the gallery's underneath it.
Finder _viewerPager() =>
    find.descendant(of: find.byType(FullScreenImageGallery), matching: find.byType(PageView));

void main() {
  setUp(() {
    useOfflineImages();
    // The video controls give haptic feedback; there is no platform to take it.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (_) async => null,
    );
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    );
  });

  group('HeroMediaGallery photo decoding', () {
    testWidgets('the full-size photo is decoded at the screen width, not at its original size', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB]));

      final photos = tester
          .widgetList<CachedNetworkImage>(find.byWidgetPredicate((w) => w is CachedNetworkImage && w.imageUrl == _photoA))
          .toList();

      expect(photos, isNotEmpty);
      final expected = propertyPhotoMemCacheWidth(tester.element(find.byType(HeroMediaGallery)));
      for (final photo in photos) {
        expect(photo.memCacheWidth, expected);
        // Width only: a height as well would stretch photos of another ratio.
        expect(photo.memCacheHeight, isNull);
      }
    });
  });

  group('HeroMediaGallery slides', () {
    testWidgets('counts each distinct photo once, even when the primary image repeats in the list', (tester) async {
      await _pumpGallery(tester, _property(imageUrl: _photoA, imageUrls: [_photoA, _photoB, _photoC]));

      expect(find.text('1 / 3'), findsOneWidget);
    });

    testWidgets('the video is the second slide, right behind the first photo', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB], videoUrl: _video));

      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.byTooltip('Play video'), findsNothing);

      await _swipeToNext(tester, find.byType(PageView));

      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.byTooltip('Play video'), findsOneWidget);
    });

    testWidgets('a listing with only a video shows it alone, without a counter', (tester) async {
      await _pumpGallery(tester, _property(videoUrl: _video));

      expect(find.byTooltip('Play video'), findsOneWidget);
      expect(find.textContaining(' / '), findsNothing);
    });

    testWidgets('shows a placeholder and no pager when the listing has no media', (tester) async {
      await _pumpGallery(tester, _property());

      expect(find.byIcon(Icons.home_outlined), findsOneWidget);
      expect(find.byType(PageView), findsNothing);
    });

    testWidgets('shows no counter for a single photo', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA]));

      expect(find.byType(PageView), findsOneWidget);
      expect(find.textContaining(' / '), findsNothing);
    });
  });

  group('HeroMediaGallery accessibility', () {
    testWidgets('a photo slide is a labelled button that says it opens the photo full screen', (tester) async {
      // Disposed in the body, not addTearDown: flutter_test verifies no
      // semantics handle is outstanding before teardown callbacks run.
      final handle = tester.ensureSemantics();

      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB, _photoC]));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Photo 1 of 3')),
        isSemantics(
          label: 'Photo 1 of 3',
          hint: 'Opens the photo full screen',
          isButton: true,
          isImage: true,
          hasTapAction: true,
        ),
      );

      handle.dispose();
    });
  });

  group('HeroMediaGallery and the full-screen viewer', () {
    testWidgets('tapping a photo opens the viewer on that photo', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB, _photoC]));
      await _swipeToNext(tester, find.byType(PageView));

      await tester.tap(find.byType(PageView));
      await tester.pumpAndSettle();

      expect(find.byType(FullScreenImageGallery), findsOneWidget);
      expect(find.descendant(of: find.byType(FullScreenImageGallery), matching: find.text('2 / 3')), findsOneWidget);
    });

    testWidgets('closing the viewer leaves the gallery on the photo the viewer ended on', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB, _photoC]));

      await tester.tap(find.byType(PageView));
      await tester.pumpAndSettle();
      await _swipeToNext(tester, _viewerPager());
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.byType(FullScreenImageGallery), findsNothing);
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgets('with a video behind the first photo, the gallery follows the viewer to the matching slide', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB, _photoC], videoUrl: _video));
      // Slides: photo 1, video, photo 2, photo 3. Go to photo 2.
      await _swipeToNext(tester, find.byType(PageView));
      await _swipeToNext(tester, find.byType(PageView));
      expect(find.text('3 / 4'), findsOneWidget);

      await tester.tap(find.byType(PageView));
      await tester.pumpAndSettle();
      // The viewer counts photos only, so it opens on photo 2 of 3.
      expect(find.descendant(of: find.byType(FullScreenImageGallery), matching: find.text('2 / 3')), findsOneWidget);

      await _swipeToNext(tester, _viewerPager());
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      // Photo 3 of 3 sits on slide 4 of 4, behind the video.
      expect(find.byType(FullScreenImageGallery), findsNothing);
      expect(find.text('4 / 4'), findsOneWidget);
    });
  });

  group('HeroMediaGallery video tour pill', () {
    testWidgets('is shown on the photos of a listing with a video', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB], videoUrl: _video));

      expect(find.text('Video tour'), findsOneWidget);
    });

    testWidgets('is not shown when the listing has no video', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB]));

      expect(find.text('Video tour'), findsNothing);
    });

    testWidgets('jumps from any photo to the video', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB, _photoC], videoUrl: _video));
      await _swipeToNext(tester, find.byType(PageView));
      await _swipeToNext(tester, find.byType(PageView));
      await _swipeToNext(tester, find.byType(PageView));
      expect(find.text('4 / 4'), findsOneWidget);

      await tester.tap(find.text('Video tour'));
      await tester.pumpAndSettle();

      expect(find.text('2 / 4'), findsOneWidget);
      expect(find.byTooltip('Play video'), findsOneWidget);
    });

    testWidgets('gives way to the video controls once the video is showing', (tester) async {
      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB], videoUrl: _video));

      await tester.tap(find.text('Video tour'));
      await tester.pumpAndSettle();

      expect(find.text('Video tour'), findsNothing);
    });

    testWidgets('is a labelled button that says where it goes', (tester) async {
      final handle = tester.ensureSemantics();

      await _pumpGallery(tester, _property(imageUrls: [_photoA, _photoB], videoUrl: _video));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Video tour')),
        isSemantics(
          label: 'Video tour',
          hint: 'Jumps to the video of this property',
          isButton: true,
          hasTapAction: true,
        ),
      );

      handle.dispose();
    });
  });

  group('HeroMediaGallery video slide', () {
    Future<FakeVideoController> pumpOnVideo(WidgetTester tester) async {
      final controller = FakeVideoController();
      await _pumpGallery(
        tester,
        _property(imageUrls: [_photoA, _photoB], videoUrl: _video),
        video: (_) => controller,
      );
      await _swipeToNext(tester, find.byType(PageView));
      return controller;
    }

    testWidgets('does not touch the video until the slide is reached', (tester) async {
      final controller = FakeVideoController();
      await _pumpGallery(
        tester,
        _property(imageUrls: [_photoA, _photoB], videoUrl: _video),
        video: (_) => controller,
      );

      expect(controller.initializeCalls, 0);

      await _swipeToNext(tester, find.byType(PageView));

      expect(controller.initializeCalls, 1);
    });

    testWidgets('waits for a tap: the first frame is shown but nothing plays', (tester) async {
      final controller = await pumpOnVideo(tester);

      expect(controller.value.isInitialized, isTrue);
      expect(controller.playCalls, 0);
      expect(find.byType(VideoProgressIndicator), findsOneWidget);
    });

    testWidgets('plays once, not on a loop', (tester) async {
      final controller = await pumpOnVideo(tester);

      await tester.tap(find.byTooltip('Play video'));
      await tester.pump();

      expect(controller.value.isPlaying, isTrue);
      expect(controller.value.isLooping, isFalse);
    });

    testWidgets('the button pauses the video while it plays', (tester) async {
      final controller = await pumpOnVideo(tester);
      await tester.tap(find.byTooltip('Play video'));
      await tester.pump();

      await tester.tap(find.byTooltip('Pause video'));
      await tester.pump();

      expect(controller.value.isPlaying, isFalse);
      expect(find.byTooltip('Play video'), findsOneWidget);
    });

    testWidgets('offers a replay when the video ends, and the replay starts it again', (tester) async {
      final controller = await pumpOnVideo(tester);
      await tester.tap(find.byTooltip('Play video'));
      await tester.pump();

      controller.finish();
      await tester.pump();

      expect(find.byTooltip('Replay video'), findsOneWidget);
      expect(find.byTooltip('Pause video'), findsNothing);

      await tester.tap(find.byTooltip('Replay video'));
      await tester.pump();

      expect(controller.value.isPlaying, isTrue);
      expect(controller.value.position, Duration.zero);
      expect(find.byTooltip('Pause video'), findsOneWidget);
    });

    testWidgets('starts with sound, which the mute button turns off', (tester) async {
      final controller = await pumpOnVideo(tester);
      expect(controller.value.volume, 1);

      await tester.tap(find.byTooltip('Mute video'));
      await tester.pump();

      expect(controller.value.volume, 0);
      expect(find.byTooltip('Unmute video'), findsOneWidget);
    });

    testWidgets('pauses when the viewer swipes on to the next photo', (tester) async {
      final controller = await pumpOnVideo(tester);
      await tester.tap(find.byTooltip('Play video'));
      await tester.pump();

      await _swipeToNext(tester, find.byType(PageView));

      expect(controller.value.isPlaying, isFalse);
    });

    testWidgets('opens full screen, paused', (tester) async {
      final controller = await pumpOnVideo(tester);
      await tester.tap(find.byTooltip('Play video'));
      await tester.pump();

      await tester.tap(find.byTooltip('Full screen'));
      await tester.pumpAndSettle();

      expect(find.byType(FullScreenVideoPlayer), findsOneWidget);
      expect(controller.value.isPlaying, isFalse);
    });

    testWidgets('shows a failure state when the video cannot load, and a tap tries again', (tester) async {
      var attempts = 0;
      await _pumpGallery(
        tester,
        _property(videoUrl: _video),
        video: (_) {
          attempts++;
          return FakeVideoController(failToInitialize: true);
        },
      );

      expect(find.byIcon(Icons.videocam_off_outlined), findsOneWidget);
      expect(attempts, 1);

      await tester.tap(find.byIcon(Icons.videocam_off_outlined));
      await tester.pumpAndSettle();

      expect(attempts, 2);
    });
  });
}
