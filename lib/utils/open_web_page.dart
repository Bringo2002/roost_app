import 'package:url_launcher/url_launcher.dart';

/// Opens [url] in an in-app browser tab (Chrome Custom Tabs on Android), and
/// falls back to the phone's browser if that is not available.
///
/// Returns whether anything opened, so the caller can tell the user when
/// nothing did.
Future<bool> openWebPage(Uri url) async {
  try {
    if (await launchUrl(url, mode: LaunchMode.inAppBrowserView)) {
      return true;
    }
  } catch (_) {
    // Fall through to the external browser.
  }
  try {
    return await launchUrl(url, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
