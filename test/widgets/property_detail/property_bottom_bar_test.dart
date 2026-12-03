import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/widgets/property_detail/property_bottom_bar.dart';

Property _property({String? deposit}) {
  return Property(
    id: 1,
    title: 'Modern Apartments',
    description: 'A lovely place to call home.',
    location: 'Kilimani, Nairobi',
    price: 60000,
    bedrooms: 2,
    type: 'RENTAL',
    landlordPhone: '+254712345678',
    available: true,
    deposit: deposit,
  );
}

Widget _host(Widget bar, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(bottomNavigationBar: bar),
  );
}

void main() {
  group('PropertyBottomBar semantics', () {
    testWidgets('the icon-only call button is a named button that activates via semantics', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var calls = 0;
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(), onCall: () => calls++, onChat: () {})),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('Call host')),
        isSemantics(label: 'Call host', isButton: true, hasTapAction: true),
      );

      tester.semantics.tap(find.semantics.byLabel('Call host'));
      expect(calls, 1);
      handle.dispose();
    });

    testWidgets('the chat button is a button named after its visible text', (tester) async {
      final handle = tester.ensureSemantics();
      var chats = 0;
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(), onCall: () {}, onChat: () => chats++)),
      );

      expect(find.text('Chat with host'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Chat with host')),
        isSemantics(label: 'Chat with host', isButton: true, hasTapAction: true),
      );

      tester.semantics.tap(find.semantics.byLabel('Chat with host'));
      expect(chats, 1);
      handle.dispose();
    });

    testWidgets('a real tap still triggers the callbacks', (tester) async {
      var calls = 0;
      var chats = 0;
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(), onCall: () => calls++, onChat: () => chats++)),
      );

      await tester.tap(find.byIcon(Icons.phone_outlined));
      await tester.tap(find.text('Chat with host'));
      expect(calls, 1);
      expect(chats, 1);
    });

    testWidgets('both buttons are localized to Swahili', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          PropertyBottomBar(property: _property(), onCall: () {}, onChat: () {}),
          locale: const Locale('sw'),
        ),
      );

      expect(find.bySemanticsLabel('Piga simu kwa mwenyeji'), findsOneWidget);
      expect(find.bySemanticsLabel('Ongea na mwenyeji'), findsOneWidget);
      expect(find.text('Ongea na mwenyeji'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('the price block is read as one sentence, not three fragments', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(), onCall: () {}, onChat: () {})),
      );

      expect(find.bySemanticsLabel('KES 60,000 per month'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^/mo$')), findsNothing);
      expect(find.bySemanticsLabel('Per month'), findsNothing);
      handle.dispose();
    });

    testWidgets('a numeric deposit is part of the same sentence, in the active currency', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(deposit: '120000'), onCall: () {}, onChat: () {})),
      );

      expect(find.bySemanticsLabel('KES 60,000 per month, Deposit: KES 120,000'), findsOneWidget);
      expect(find.text('Deposit: KES 120,000'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('a free-text deposit is passed through as written', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(deposit: 'Two months'), onCall: () {}, onChat: () {})),
      );

      expect(find.bySemanticsLabel('KES 60,000 per month, Deposit: Two months'), findsOneWidget);
      handle.dispose();
    });
  });

  group('PropertyBottomBar touch targets', () {
    testWidgets('the call and chat buttons are at least 44px', (tester) async {
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(), onCall: () {}, onChat: () {})),
      );

      final call = tester.getSize(find.ancestor(of: find.byIcon(Icons.phone_outlined), matching: find.byType(Container)).first);
      final chat = tester.getSize(find.ancestor(of: find.text('Chat with host'), matching: find.byType(Container)).first);
      expect(call.width, greaterThanOrEqualTo(44));
      expect(call.height, greaterThanOrEqualTo(44));
      expect(chat.height, greaterThanOrEqualTo(44));
    });
  });

  group('PropertyBottomBar apply button', () {
    testWidgets('is hidden, and chat keeps its label, when onApply is null', (tester) async {
      await tester.pumpWidget(
        _host(PropertyBottomBar(property: _property(), onCall: () {}, onChat: () {})),
      );

      expect(find.text('Apply'), findsNothing);
      expect(find.text('Chat with host'), findsOneWidget);
    });

    testWidgets('shows an Apply button that triggers onApply, and chat becomes an icon', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      var applies = 0;
      var chats = 0;
      await tester.pumpWidget(
        _host(
          PropertyBottomBar(
            property: _property(),
            onCall: () {},
            onChat: () => chats++,
            onApply: () => applies++,
          ),
        ),
      );

      expect(find.text('Apply'), findsOneWidget);
      expect(find.text('Chat with host'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Apply')),
        isSemantics(label: 'Apply', isButton: true, hasTapAction: true),
      );
      // Chat stays reachable by name for screen readers.
      expect(find.bySemanticsLabel('Chat with host'), findsOneWidget);

      await tester.tap(find.text('Apply'));
      await tester.tap(find.byIcon(Icons.chat_bubble_outline));
      expect(applies, 1);
      expect(chats, 1);
      handle.dispose();
    });
  });
}

