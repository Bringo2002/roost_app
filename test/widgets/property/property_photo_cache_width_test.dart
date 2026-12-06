import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/widgets/property/property_image.dart';

void main() {
  Future<int> widthFor(
    WidgetTester tester, {
    double width = double.infinity,
  }) async {
    late int result;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(size: Size(400, 800), devicePixelRatio: 2.5),
        child: Builder(
          builder: (context) {
            result = propertyPhotoMemCacheWidth(context, width: width);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    return result;
  }

  testWidgets('uses the screen width when the widget has no finite width',
      (tester) async {
    expect(await widthFor(tester), 1000); // 400 * 2.5
  });

  testWidgets('uses the widget width when it is finite', (tester) async {
    expect(await widthFor(tester, width: 300), 750); // 300 * 2.5
  });
}
