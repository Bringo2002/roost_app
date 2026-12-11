import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/widgets/property/photo_thumbnail_url.dart';

void main() {
  const base = 'https://photos.example.com';

  group('photoThumbnailUrl', () {
    test('inserts the width before the extension', () {
      expect(
        photoThumbnailUrl('$base/properties/abc-123.jpg'),
        '$base/properties/abc-123_w640.jpg',
      );
    });

    test('keeps a .jpeg extension and its case', () {
      expect(photoThumbnailUrl('$base/properties/abc.jpeg'), '$base/properties/abc_w640.jpeg');
      expect(photoThumbnailUrl('$base/properties/abc.JPG'), '$base/properties/abc_w640.JPG');
    });

    test('names the copy the way the backend does, for the width it makes', () {
      expect(kPhotoThumbnailWidth, 640);
    });

    test('leaves a thumbnail alone', () {
      const thumbnail = '$base/properties/abc_w640.jpg';
      expect(photoThumbnailUrl(thumbnail), thumbnail);
    });

    test('leaves photos the backend does not make copies of alone', () {
      for (final url in [
        '$base/properties/tour.mp4',
        '$base/properties/photo.png',
        '$base/attachments/abc.jpg',
        '$base/properties/abc',
        '$base/properties/.jpg',
        'https://other.example.net/photos/abc.jpg',
      ]) {
        expect(photoThumbnailUrl(url), url, reason: url);
      }
    });

    test('leaves URLs with a query string or fragment alone', () {
      expect(photoThumbnailUrl('$base/properties/abc.jpg?v=2'), '$base/properties/abc.jpg?v=2');
      expect(photoThumbnailUrl('$base/properties/abc.jpg#top'), '$base/properties/abc.jpg#top');
    });

    test('is not fooled by a dot in the host or a folder', () {
      expect(photoThumbnailUrl('$base/properties/v1.2/abc'), '$base/properties/v1.2/abc');
    });

    test('returns text that is not a URL unchanged', () {
      expect(photoThumbnailUrl(''), '');
      expect(photoThumbnailUrl('not a url'), 'not a url');
    });
  });
}
