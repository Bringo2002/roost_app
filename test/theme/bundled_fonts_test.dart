import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The app font is bundled so it never has to be downloaded. google_fonts only
/// finds a weight if its file is in the asset bundle under this exact name, so
/// a missing or misnamed file would silently bring the download back.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const weights = ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold', 'Black'];

  for (final weight in weights) {
    test('Inter $weight is bundled', () async {
      final data = await rootBundle.load('google_fonts/Inter-$weight.ttf');

      // A real font file is hundreds of kilobytes; this catches an empty placeholder.
      expect(data.lengthInBytes, greaterThan(100 * 1024));
    });
  }

  test('the Inter license ships with the font', () async {
    final license = await rootBundle.loadString('google_fonts/OFL.txt');

    expect(license, contains('SIL Open Font License'));
  });
}
