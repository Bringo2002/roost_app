import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/models/property.dart';
import 'package:roost_app/widgets/property_detail/dual_contact_card.dart';

Property _property({String managerRole = 'CARETAKER', String? caretakerName = 'Jane Caretaker'}) {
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
    managerRole: managerRole,
    caretakerName: caretakerName,
    caretakerPhone: '+254700111222',
    landlordName: 'Brian Owner',
  );
}

Widget _host(Property property) {
  return MaterialApp(home: Scaffold(body: SingleChildScrollView(child: DualContactCard(property: property))));
}

void main() {
  group('DualContactCard visibility', () {
    testWidgets('shows both contacts for a caretaker-managed listing', (tester) async {
      await tester.pumpWidget(_host(_property()));

      expect(find.text('Property Contacts'), findsOneWidget);
      expect(find.text('Jane Caretaker'), findsOneWidget);
      expect(find.text('Brian Owner'), findsOneWidget);
    });

    testWidgets('is hidden for a direct landlord', (tester) async {
      await tester.pumpWidget(_host(_property(managerRole: 'LANDLORD')));

      expect(find.text('Property Contacts'), findsNothing);
    });

    testWidgets('is hidden when there is no caretaker name', (tester) async {
      await tester.pumpWidget(_host(_property(caretakerName: null)));

      expect(find.text('Property Contacts'), findsNothing);
    });
  });

  group('DualContactCard contact buttons', () {
    testWidgets('there are a call and a WhatsApp button for each contact', (tester) async {
      await tester.pumpWidget(_host(_property()));

      expect(find.byType(IconButton), findsNWidgets(4));
    });

    testWidgets('every one has a touch target of at least 44x44', (tester) async {
      await tester.pumpWidget(_host(_property()));

      for (var i = 0; i < 4; i++) {
        final size = tester.getSize(find.byType(IconButton).at(i));
        expect(size.width, greaterThanOrEqualTo(44), reason: 'button $i');
        expect(size.height, greaterThanOrEqualTo(44), reason: 'button $i');
      }
    });

    testWidgets('neighbouring touch targets do not overlap', (tester) async {
      await tester.pumpWidget(_host(_property()));

      final call = tester.getRect(find.byType(IconButton).at(0));
      final whatsapp = tester.getRect(find.byType(IconButton).at(1));
      expect(call.right, lessThanOrEqualTo(whatsapp.left));
    });

    testWidgets('each is named for the person it contacts', (tester) async {
      await tester.pumpWidget(_host(_property()));

      // IconButton exposes its tooltip as the accessible name and gives the
      // button role, so the names are what needs pinning down.
      final names = tester.widgetList<IconButton>(find.byType(IconButton)).map((b) => b.tooltip);
      expect(names, [
        'Call Jane Caretaker',
        'WhatsApp Jane Caretaker',
        'Call Brian Owner',
        'WhatsApp Brian Owner',
      ]);
    });
  });
}
