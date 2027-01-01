import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/widgets/search/search_header_surface.dart';

void main() {
  testWidgets('asks for dark status bar icons and stays full width',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Column(
        children: [SearchHeaderSurface(child: SizedBox.shrink())],
      ),
    ));

    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.descendant(
        of: find.byType(SearchHeaderSurface),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
    );
    expect(region.value.statusBarIconBrightness, Brightness.dark);
    expect(
      tester.getSize(find.byType(SearchHeaderSurface)).width,
      tester.getSize(find.byType(MaterialApp)).width,
    );
  });
}
