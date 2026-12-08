import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/open_web_page.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// Fake for `url_launcher`'s platform interface, so opening a page is
/// testable without a real platform channel. [handler] decides, per launch
/// mode, whether the launch works, fails, or throws.
class _FakeUrlLauncher extends UrlLauncherPlatform {
  _FakeUrlLauncher(this.handler);

  final Future<bool> Function(PreferredLaunchMode mode) handler;
  final List<String> launchedUrls = [];
  final List<PreferredLaunchMode> modes = [];

  // Abstract getter with no default body in url_launcher_platform_interface
  // 2.3.x; this fake never renders a Link widget, so null is correct.
  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrls.add(url);
    modes.add(options.mode);
    return handler(options.mode);
  }
}

void main() {
  final originalLauncher = UrlLauncherPlatform.instance;
  final page = Uri.parse('https://roost-web-chi.vercel.app/privacy');

  tearDown(() {
    UrlLauncherPlatform.instance = originalLauncher;
  });

  test('opens the page in an in-app browser tab first', () async {
    final fake = _FakeUrlLauncher((mode) async => true);
    UrlLauncherPlatform.instance = fake;

    final opened = await openWebPage(page);

    expect(opened, isTrue);
    expect(fake.launchedUrls, [page.toString()]);
    expect(fake.modes, [PreferredLaunchMode.inAppBrowserView]);
  });

  test('falls back to the external browser when the in-app tab is unavailable', () async {
    final fake = _FakeUrlLauncher((mode) async => mode == PreferredLaunchMode.externalApplication);
    UrlLauncherPlatform.instance = fake;

    final opened = await openWebPage(page);

    expect(opened, isTrue);
    expect(fake.modes, [PreferredLaunchMode.inAppBrowserView, PreferredLaunchMode.externalApplication]);
  });

  test('falls back to the external browser when the in-app tab throws', () async {
    final fake = _FakeUrlLauncher((mode) async {
      if (mode == PreferredLaunchMode.inAppBrowserView) throw Exception('no custom tabs');
      return true;
    });
    UrlLauncherPlatform.instance = fake;

    expect(await openWebPage(page), isTrue);
    expect(fake.modes.last, PreferredLaunchMode.externalApplication);
  });

  test('reports failure when nothing can open the page', () async {
    UrlLauncherPlatform.instance = _FakeUrlLauncher((mode) async => false);

    expect(await openWebPage(page), isFalse);
  });

  test('reports failure when both launches throw', () async {
    UrlLauncherPlatform.instance = _FakeUrlLauncher((mode) async => throw Exception('no browser'));

    expect(await openWebPage(page), isFalse);
  });
}
