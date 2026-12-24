import 'dart:typed_data';

import 'package:roost_app/services/api_service.dart';

/// Documents that back a listing (a title deed, a utility bill, a letter of
/// authority). They are kept in private storage: the server never gives them a
/// web address, only an id, and only an admin can read one back.
///
/// A listing refers to each document by a reference, `private-doc:<id>`, in its
/// `documentUrls`. That is the format the backend accepts; any other entry is
/// refused when the listing is saved.
class PropertyDocumentService {
  PropertyDocumentService._();

  static const String _endpoint = '/api/verification/property-documents';

  static const String _refPrefix = 'private-doc:';

  /// The document types a lister can attach, as shown in the wizard, in order.
  /// Identity documents are not here: they go through identity verification.
  static const List<String> typeLabels = [
    'Title Deed / Ownership',
    'Utility Bill (Water/Power)',
    'Letter of Authority',
  ];

  /// The backend's name for each label in [typeLabels].
  static const Map<String, String> _backendTypes = {
    'Title Deed / Ownership': 'TITLE_DEED',
    'Utility Bill (Water/Power)': 'UTILITY_BILL',
    'Letter of Authority': 'LETTER_OF_AUTHORITY',
  };

  static final RegExp _refPattern = RegExp(r'^private-doc:([1-9][0-9]{0,17})$');

  /// The id a reference points at, or null if [ref] is not a document reference.
  static int? idOf(String ref) {
    final match = _refPattern.firstMatch(ref);
    return match == null ? null : int.parse(match.group(1)!);
  }

  /// Whether [entry] is a reference to a private document.
  static bool isRef(String entry) => idOf(entry) != null;

  /// The name to show for a document in a listing's document list.
  ///
  /// A reference carries no name, so [label] (the type the lister picked when
  /// attaching it) is used, or a plain fallback when the draft was restored and
  /// the label is gone. Other entries are older web addresses or file names; they
  /// show their last path segment.
  static String titleFor(String entry, {String? label}) {
    if (isRef(entry)) {
      return label ?? 'Uploaded document';
    }
    return entry.split('/').last.replaceAll('_', ' ');
  }

  /// Uploads [bytes] as the document type named by [docTypeLabel] (one of
  /// [typeLabels]) and returns the reference to store in the listing.
  ///
  /// Throws [ApiException] when the server refuses the file, for example a type
  /// it does not accept or a file over its size limit.
  static Future<String> upload({
    required Uint8List bytes,
    required String fileName,
    required String docTypeLabel,
  }) async {
    final backendType = _backendTypes[docTypeLabel];
    if (backendType == null) {
      throw ArgumentError.value(
          docTypeLabel, 'docTypeLabel', 'is not a property document type');
    }
    final json = await ApiService.postMultipart(
      _endpoint,
      fileField: 'file',
      bytes: bytes,
      fileName: fileName,
      fields: {'docType': backendType},
    ) as Map<String, dynamic>;
    return '$_refPrefix${json['id'] as int}';
  }
}
