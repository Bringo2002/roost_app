import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/widgets/property_detail/community_check_prompt.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  group('CommunityCheckPrompt', () {
    testWidgets('asks the question in English and offers the confirm button', (tester) async {
      await tester.pumpWidget(_wrap(CommunityCheckPrompt(onConfirm: () {})));

      expect(find.text('Did this listing match what was advertised?'), findsOneWidget);
      expect(
        find.text('Since you applied to this property, your answer helps build trust for other renters.'),
        findsOneWidget,
      );
      expect(find.text('Confirm accuracy'), findsOneWidget);
    });

    testWidgets('tapping the button calls onConfirm', (tester) async {
      var confirmed = 0;
      await tester.pumpWidget(_wrap(CommunityCheckPrompt(onConfirm: () => confirmed++)));

      await tester.tap(find.text('Confirm accuracy'));

      expect(confirmed, 1);
    });

    testWidgets('the button is a named button with a touch target of at least 44px', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_wrap(CommunityCheckPrompt(onConfirm: () {})));

      expect(
        tester.getSemantics(find.bySemanticsLabel('Confirm accuracy')),
        isSemantics(label: 'Confirm accuracy', isButton: true, hasTapAction: true),
      );
      expect(tester.getSize(find.byType(OutlinedButton)).height, greaterThanOrEqualTo(44));
      handle.dispose();
    });

    testWidgets('is fully Swahili in Swahili', (tester) async {
      await tester.pumpWidget(
        _wrap(CommunityCheckPrompt(onConfirm: () {}), locale: const Locale('sw')),
      );

      expect(find.text('Je, tangazo hili lililingana na lilivyotangazwa?'), findsOneWidget);
      expect(
        find.text('Kwa kuwa uliomba mali hii, jibu lako husaidia kujenga imani kwa wapangaji wengine.'),
        findsOneWidget,
      );
      expect(find.text('Thibitisha usahihi'), findsOneWidget);
      expect(find.text('Confirm accuracy'), findsNothing);
    });
  });
}
