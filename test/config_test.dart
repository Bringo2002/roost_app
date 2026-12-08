import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/config.dart';

void main() {
  test('the privacy policy is the /privacy page of the public website, over https', () {
    final url = Uri.parse(AppConfig.privacyPolicyUrl);

    expect(url.scheme, 'https');
    expect(url.path, '/privacy');
    expect(AppConfig.privacyPolicyUrl, startsWith(AppConfig.webBaseUrl));
  });
}
