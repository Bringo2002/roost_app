import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/widgets/common/hero_fade_route.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  group('route type by platform', () {
    test('Android gets an opaque fade route', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;

      final route = heroFadeRoute<void>(builder: (_) => const SizedBox());

      expect(route, isA<PageRouteBuilder<void>>());
      final fade = route as PageRouteBuilder<void>;
      expect(fade.opaque, isTrue);
      expect(fade.transitionDuration, const Duration(milliseconds: 350));
      expect(
        fade.reverseTransitionDuration,
        const Duration(milliseconds: 300),
      );
    });

    test('iOS keeps the platform route and its swipe-back', () {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

      final route = heroFadeRoute<void>(builder: (_) => const SizedBox());

      expect(route, isA<MaterialPageRoute<void>>());
    });
  });

  group('on the default (Android) test platform', () {
    const detailKey = ValueKey('detail-photo');

    Widget app({required bool reduceMotion}) {
      return MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: GestureDetector(
              key: const ValueKey('open'),
              // The child is an empty SizedBox, which takes no taps of its own;
              // without this the tap lands on nothing and the route never opens.
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(context).push(
                heroFadeRoute<void>(
                  builder: (_) => const Scaffold(
                    body: Hero(
                      tag: 'photo',
                      child: SizedBox(key: detailKey, width: 80, height: 80),
                    ),
                  ),
                ),
              ),
              child: const Hero(
                tag: 'photo',
                child: SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      );
    }

    // The nearest HeroMode above the detail page's Hero. It is found through
    // the Hero widget, not its child: while the photo is flying, the child is
    // lifted into the overlay, where it has no HeroMode above it.
    HeroMode detailHeroMode(WidgetTester tester) => tester.widget<HeroMode>(
          find
              .ancestor(
                of: find.descendant(
                  of: find.byType(Scaffold).last,
                  matching: find.byType(Hero),
                ),
                matching: find.byType(HeroMode),
              )
              .first,
        );

    testWidgets('with motion on, the page opens and its Hero is enabled',
        (tester) async {
      await tester.pumpWidget(app(reduceMotion: false));

      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(detailHeroMode(tester).enabled, isTrue);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(detailKey), findsOneWidget);
    });

    testWidgets('with reduced motion, the page shows at once and has no Hero',
        (tester) async {
      await tester.pumpWidget(app(reduceMotion: true));

      await tester.tap(find.byKey(const ValueKey('open')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(find.byKey(detailKey), findsOneWidget);
      expect(detailHeroMode(tester).enabled, isFalse);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
