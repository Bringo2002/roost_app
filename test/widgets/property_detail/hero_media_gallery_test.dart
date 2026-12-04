import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/widgets/property_detail/hero_media_gallery.dart';

void main() {
  group('propertyPhotoHeroTag', () {
    test('is stable, so the thumbnail and the viewer agree on it', () {
      expect(propertyPhotoHeroTag(7, 2), propertyPhotoHeroTag(7, 2));
    });

    test('differs per photo of the same property', () {
      expect(propertyPhotoHeroTag(7, 0), isNot(propertyPhotoHeroTag(7, 1)));
    });

    test('differs per property for the same photo index', () {
      expect(propertyPhotoHeroTag(7, 0), isNot(propertyPhotoHeroTag(8, 0)));
    });

    test('keeps property 1 / photo 11 apart from property 11 / photo 1', () {
      expect(propertyPhotoHeroTag(1, 11), isNot(propertyPhotoHeroTag(11, 1)));
    });

    test('never equals the listing card Hero tag for the same property', () {
      expect(propertyPhotoHeroTag(7, 0), isNot('property-image-7'));
    });
  });

  group('videoSlideIndex', () {
    test('sits right behind the first photo', () {
      expect(videoSlideIndex(1), 1);
      expect(videoSlideIndex(5), 1);
    });

    test('is the only slide when there are no photos', () {
      expect(videoSlideIndex(0), 0);
    });
  });

  group('slideIndexForPhoto', () {
    test('is the photo index when there is no video', () {
      expect(slideIndexForPhoto(0, hasVideo: false), 0);
      expect(slideIndexForPhoto(3, hasVideo: false), 3);
    });

    test('keeps the first photo on slide 0 when there is a video', () {
      expect(slideIndexForPhoto(0, hasVideo: true), 0);
    });

    test('moves every later photo along by one, behind the video', () {
      expect(slideIndexForPhoto(1, hasVideo: true), 2);
      expect(slideIndexForPhoto(3, hasVideo: true), 4);
    });
  });

  group('photoIndexForSlide', () {
    test('is the slide index when there is no video', () {
      expect(photoIndexForSlide(2, hasVideo: false, photoCount: 3), 2);
    });

    test('is null on the video slide', () {
      expect(photoIndexForSlide(1, hasVideo: true, photoCount: 3), isNull);
      expect(photoIndexForSlide(0, hasVideo: true, photoCount: 0), isNull);
    });

    test('maps the slides around the video back to their photos', () {
      expect(photoIndexForSlide(0, hasVideo: true, photoCount: 3), 0);
      expect(photoIndexForSlide(2, hasVideo: true, photoCount: 3), 1);
      expect(photoIndexForSlide(3, hasVideo: true, photoCount: 3), 2);
    });

    test('inverts slideIndexForPhoto for every photo', () {
      for (var photo = 0; photo < 6; photo++) {
        final slide = slideIndexForPhoto(photo, hasVideo: true);
        expect(photoIndexForSlide(slide, hasVideo: true, photoCount: 6), photo);
      }
    });
  });
}
