import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/pages/admin/private_document_preview.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/widgets/common/full_screen_image_gallery.dart';

/// The admin review tile for a private listing document. HTTP is stubbed
/// through [ApiService.client] and the token through
/// [AuthService.getTokenOverride]; both are reset in tearDown.
void main() {
  // A 1x1 transparent PNG.
  final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
  final pdf = Uint8List.fromList('%PDF-1.4 test'.codeUnits);

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  Future<void> pumpTile(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(
        body: Center(
          child: SizedBox(
            width: 160,
            height: 140,
            child: PrivateDocumentPreview(reference: 'private-doc:7', docNumber: 2),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  void serve(List<int> body, {int status = 200}) {
    ApiService.client = MockClient((request) async {
      expect(request.url.path, '/api/admin/verification/documents/7/file');
      return http.Response.bytes(body, status);
    });
  }

  testWidgets('shows a stored image from memory', (tester) async {
    serve(png);

    await pumpTile(tester);

    expect(find.byType(Image), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).image, isA<MemoryImage>());
  });

  testWidgets('tapping an image opens it in the full-screen viewer', (tester) async {
    serve(png);
    await pumpTile(tester);

    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();

    expect(find.byType(FullScreenImageGallery), findsOneWidget);
  });

  testWidgets('a PDF is offered to open, not drawn', (tester) async {
    serve(pdf);

    await pumpTile(tester);

    expect(find.text('PDF. Tap to open.'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('a file that is neither says it cannot be previewed', (tester) async {
    serve([1, 2, 3, 4]);

    await pumpTile(tester);

    expect(find.text('This file type can\'t be previewed.'), findsOneWidget);
  });

  testWidgets('a failed fetch offers a retry that loads the file', (tester) async {
    var calls = 0;
    ApiService.client = MockClient((_) async {
      calls++;
      return calls == 1 ? http.Response('{"error":"down"}', 503) : http.Response.bytes(png, 200);
    });

    await pumpTile(tester);
    expect(find.text('Could not load. Tap to retry.'), findsOneWidget);

    await tester.tap(find.text('Could not load. Tap to retry.'));
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(find.text('Could not load. Tap to retry.'), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('leaving the screen while the file loads does nothing and does not throw',
      (tester) async {
    ApiService.client = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return http.Response.bytes(png, 200);
    });
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(
        body: PrivateDocumentPreview(reference: 'private-doc:7', docNumber: 1),
      ),
    ));

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox())));
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.takeException(), isNull);
  });
}
