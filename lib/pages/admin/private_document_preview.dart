import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/services/property_document_service.dart';
import 'package:roost_app/theme/app_colors.dart';
import 'package:roost_app/widgets/common/full_screen_image_gallery.dart';

/// One of a listing's private documents, as a tile in the admin review sheet.
///
/// A private document has no web address, so the tile fetches the file from
/// the server (which records that an admin viewed it) and shows it from
/// memory: nothing is cached on disk, apart from a PDF's temporary copy that
/// the device's viewer needs and that is removed when the tile goes away.
class PrivateDocumentPreview extends StatefulWidget {
  const PrivateDocumentPreview({
    super.key,
    required this.reference,
    required this.docNumber,
  });

  /// The listing's `private-doc:<id>` entry for this document.
  final String reference;

  /// Position in the listing's document list, counting from 1.
  final int docNumber;

  @override
  State<PrivateDocumentPreview> createState() => _PrivateDocumentPreviewState();
}

class _PrivateDocumentPreviewState extends State<PrivateDocumentPreview> {
  Uint8List? _bytes;
  bool _failed = false;
  File? _tempPdf;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    try {
      _tempPdf?.deleteSync();
    } catch (_) {
      // Already gone, or the viewer still has it; the OS clears temp files.
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (_failed) setState(() => _failed = false);
    try {
      final bytes = await PropertyDocumentService.fileForReview(widget.reference);
      if (!mounted) return;
      setState(() => _bytes = bytes);
    } catch (e) {
      debugPrint('Could not load ${widget.reference} for review: $e');
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  Future<void> _openPdf(Uint8List bytes) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/listing_document_${widget.docNumber}.pdf');
      await file.writeAsBytes(bytes, flush: true);
      _tempPdf = file;
      final result = await OpenFilex.open(file.path);
      if (result.type != ResultType.done && mounted) _snack(result.message);
    } catch (_) {
      if (mounted) _snack('Could not open the PDF.');
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context)!.auditDocProofLabel(widget.docNumber);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.zinc900,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.skyBlue.withAlpha(80)),
      ),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: SizedBox.expand(child: _buildContent(label)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(String label) {
    if (_failed) {
      return _tile(
        icon: Icons.refresh_rounded,
        text: 'Could not load. Tap to retry.',
        onTap: _load,
        semanticLabel: '$label. Could not load. Retry',
      );
    }
    final bytes = _bytes;
    if (bytes == null) {
      return const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    switch (PropertyDocumentService.kindOf(bytes)) {
      case StoredDocumentKind.image:
        return Semantics(
          image: true,
          label: label,
          hint: 'Opens the document full screen',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // The bytes go straight from memory to the viewer.
            onTap: () => FullScreenImageGallery.openMemory(
              context,
              [bytes],
              semanticLabelFor: (_) => label,
            ),
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              width: double.infinity,
              errorBuilder: (_, __, ___) => _tile(
                icon: Icons.broken_image_outlined,
                text: 'This image could not be shown.',
              ),
            ),
          ),
        );
      case StoredDocumentKind.pdf:
        return _tile(
          icon: Icons.picture_as_pdf_outlined,
          text: 'PDF. Tap to open.',
          onTap: () => _openPdf(bytes),
          semanticLabel: '$label. PDF. Opens in another app',
        );
      case StoredDocumentKind.other:
        return _tile(
          icon: Icons.description,
          text: 'This file type can\'t be previewed.',
        );
    }
  }

  Widget _tile({
    required IconData icon,
    required String text,
    VoidCallback? onTap,
    String? semanticLabel,
  }) {
    final content = Container(
      color: Colors.grey[900],
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: AppColors.skyBlue, size: 28),
          const SizedBox(height: 6),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      ),
    );
  }
}
