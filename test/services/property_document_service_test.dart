import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roost_app/config.dart';
import 'package:roost_app/services/api_service.dart';
import 'package:roost_app/services/auth_service.dart';
import 'package:roost_app/services/property_document_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);

  setUp(() {
    AuthService.getTokenOverride = () async => 'test-token';
  });

  tearDown(() {
    ApiService.client = http.Client();
    AuthService.getTokenOverride = null;
  });

  group('references', () {
    test('idOf reads the id from a document reference', () {
      expect(PropertyDocumentService.idOf('private-doc:41'), 41);
    });

    test('anything else is not a reference', () {
      for (final entry in [
        '',
        'private-doc:',
        'private-doc:0',
        'private-doc:007',
        'private-doc:-3',
        'private-doc:4 1',
        ' private-doc:41',
        'private-doc:41/x',
        'https://res.cloudinary.com/x/deed.jpg',
        'Title_Deed_scan.jpg',
      ]) {
        expect(PropertyDocumentService.idOf(entry), isNull, reason: entry);
        expect(PropertyDocumentService.isRef(entry), isFalse, reason: entry);
      }
    });

    test('isRef is true for a reference', () {
      expect(PropertyDocumentService.isRef('private-doc:41'), isTrue);
    });
  });

  group('titleFor', () {
    test('a reference shows the type the lister picked', () {
      expect(
          PropertyDocumentService.titleFor('private-doc:41',
              label: 'Title Deed / Ownership'),
          'Title Deed / Ownership');
    });

    test('a reference with no label shows a plain fallback, never the id', () {
      expect(PropertyDocumentService.titleFor('private-doc:41'),
          'Uploaded document');
    });

    test('an older web address or file name shows its last segment', () {
      expect(
          PropertyDocumentService.titleFor(
              'https://res.cloudinary.com/x/Title_Deed_scan.jpg'),
          'Title Deed scan.jpg');
      expect(PropertyDocumentService.titleFor('Utility_Bill_may.pdf'),
          'Utility Bill may.pdf');
    });
  });

  group('upload', () {
    test('sends the file and the backend type to the property documents endpoint',
        () async {
      late http.Request seen;
      ApiService.client = MockClient((request) async {
        seen = request;
        return http.Response(
          '{"id": 41, "docType": "TITLE_DEED", "status": "SUBMITTED"}',
          201,
        );
      });

      final ref = await PropertyDocumentService.upload(
        bytes: bytes,
        fileName: 'deed.jpg',
        docTypeLabel: 'Title Deed / Ownership',
      );

      expect(ref, 'private-doc:41');
      expect(seen.url.toString(),
          '${AppConfig.baseUrl}/api/verification/property-documents');
      expect(latin1.decode(seen.bodyBytes), contains('TITLE_DEED'));
      expect(latin1.decode(seen.bodyBytes), contains('filename="deed.jpg"'));
    });

    test('every label offered in the wizard maps to a backend type', () async {
      final sent = <String>[];
      ApiService.client = MockClient((request) async {
        sent.add(latin1.decode(request.bodyBytes));
        return http.Response('{"id": 1}', 201);
      });

      for (final label in PropertyDocumentService.typeLabels) {
        await PropertyDocumentService.upload(
            bytes: bytes, fileName: 'a.jpg', docTypeLabel: label);
      }

      expect(sent, hasLength(PropertyDocumentService.typeLabels.length));
      expect(sent[0], contains('TITLE_DEED'));
      expect(sent[1], contains('UTILITY_BILL'));
      expect(sent[2], contains('LETTER_OF_AUTHORITY'));
    });

    test('a label it does not know is refused before anything is sent',
        () async {
      var called = false;
      ApiService.client = MockClient((_) async {
        called = true;
        return http.Response('{"id": 1}', 201);
      });

      expect(
        PropertyDocumentService.upload(
            bytes: bytes, fileName: 'a.jpg', docTypeLabel: 'National ID / Passport'),
        throwsArgumentError,
      );
      expect(called, isFalse);
    });

    test('a refusal from the server surfaces its message', () async {
      ApiService.client = MockClient((_) async => http.Response(
          '{"error":"Choose a property document type, such as a title deed."}',
          400));

      expect(
        PropertyDocumentService.upload(
            bytes: bytes,
            fileName: 'a.jpg',
            docTypeLabel: 'Title Deed / Ownership'),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 400)),
      );
    });
  });

  group('reviewing a stored document', () {
    test('fileForReview asks the admin file endpoint for that document', () async {
      late http.Request seen;
      ApiService.client = MockClient((request) async {
        seen = request;
        return http.Response.bytes(bytes, 200);
      });

      final file = await PropertyDocumentService.fileForReview('private-doc:7');

      expect(file, bytes);
      expect(seen.method, 'GET');
      expect(seen.url.toString(),
          '${AppConfig.baseUrl}/api/admin/verification/documents/7/file');
      expect(seen.headers['Authorization'], 'Bearer test-token');
    });

    test('fileForReview refuses an entry that is not a reference, without asking', () {
      var called = false;
      ApiService.client = MockClient((_) async {
        called = true;
        return http.Response('', 200);
      });

      expect(() => PropertyDocumentService.fileForReview('https://res.cloudinary.com/x/a.jpg'),
          throwsArgumentError);
      expect(called, isFalse);
    });

    test('a refusal from the server surfaces as an ApiException', () {
      ApiService.client = MockClient(
          (_) async => http.Response('{"error":"Document not found."}', 404));

      expect(
        PropertyDocumentService.fileForReview('private-doc:7'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 404)),
      );
    });
  });

  group('kindOf', () {
    StoredDocumentKind kind(List<int> start) =>
        PropertyDocumentService.kindOf(Uint8List.fromList(start));

    test('recognises a JPEG, a PNG and a PDF by their first bytes', () {
      expect(kind([0xFF, 0xD8, 0xFF, 0xE0, 0x00]), StoredDocumentKind.image);
      expect(kind([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00]), StoredDocumentKind.image);
      expect(kind('%PDF-1.7'.codeUnits), StoredDocumentKind.pdf);
    });

    test('anything else, including a file too short to tell, is other', () {
      expect(kind([]), StoredDocumentKind.other);
      expect(kind([0xFF, 0xD8]), StoredDocumentKind.other);
      expect(kind([0x89, 0x50, 0x4E, 0x47]), StoredDocumentKind.other);
      expect(kind('GIF89a'.codeUnits), StoredDocumentKind.other);
      expect(kind('<html>'.codeUnits), StoredDocumentKind.other);
    });
  });
}
