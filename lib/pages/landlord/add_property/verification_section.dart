// ignore_for_file: invalid_use_of_protected_member
//
// Verification checklist and ownership-document upload.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _VerificationSection on _AddPropertyPageState {
  Widget _buildVerificationChecklistCard() {
    final bool isEarned = _isEarnedVerified;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isEarned
              ? AppColors.successAccent.withValues(alpha: 0.4)
              : Colors.white.withValues(alpha: 0.08),
        ),
        boxShadow: [
          if (isEarned)
            BoxShadow(
              color: AppColors.successAccent.withValues(alpha: 0.15),
              blurRadius: 16,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.shield_outlined,
                      color: AppColors.successAccent, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'Earn Your VERIFIED Badge',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isEarned
                      ? AppColors.successAccent.withValues(alpha: 0.2)
                      : Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$_verificationScore / 3 Done',
                  style: TextStyle(
                    color: isEarned ? AppColors.successAccent : Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _verificationScore / 3.0,
              backgroundColor: Colors.white.withValues(alpha: 0.08),
              valueColor: AlwaysStoppedAnimation<Color>(
                  isEarned ? AppColors.successAccent : AppColors.landlordAccent),
              minHeight: 6,
            ),
          ),
          const SizedBox(height: 16),
          _buildChecklistItem(
            title: 'Phone Number Confirmed',
            subtitle: _checklist.phone.subtitle,
            isComplete: _checklist.phone.complete,
            icon: Icons.phone_android_rounded,
          ),
          const SizedBox(height: 10),
          _buildChecklistItem(
            title: 'On-Site Check Passed',
            subtitle: _checklist.onSite.subtitle,
            isComplete: _checklist.onSite.complete,
            icon: Icons.my_location_rounded,
          ),
          const SizedBox(height: 10),
          _buildChecklistItem(
            title: 'Photos Approved',
            subtitle: _checklist.photos.subtitle,
            isComplete: _checklist.photos.complete,
            icon: Icons.photo_library_outlined,
          ),
          const SizedBox(height: 10),
          _buildChecklistItem(
            title: 'Ownership / Utility Proof (optional)',
            subtitle: _checklist.documents.subtitle,
            isComplete: _checklist.documents.complete,
            icon: Icons.description_outlined,
          ),
          const SizedBox(height: 14),
          if (isEarned)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.successAccent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: AppColors.successAccent.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.verified_rounded,
                      color: AppColors.successAccent, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '🎉 All requirements met! This property will feature the official VERIFIED checkmark badge.',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 1.3),
                    ),
                  ),
                ],
              ),
            )
          else
            Text(
              'A confirmed phone, a passed on-site check and approved photos earn top feed placement and the official VERIFIED badge.',
              style:
                  TextStyle(color: Colors.grey[400], fontSize: 12, height: 1.3),
            ),
        ],
      ),
    );
  }

  Widget _buildChecklistItem({
    required String title,
    required String subtitle,
    required bool isComplete,
    required IconData icon,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: isComplete
                ? AppColors.successAccent.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.05),
            shape: BoxShape.circle,
          ),
          child: Icon(
            isComplete
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            color: isComplete ? AppColors.successAccent : Colors.grey[500],
            size: 18,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: isComplete ? Colors.white : Colors.grey[300],
                  fontSize: 13,
                  fontWeight: isComplete ? FontWeight.bold : FontWeight.w500,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(color: Colors.grey[500], fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDocumentUploadSection() {
    const docTypes = PropertyDocumentService.typeLabels;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Upload Verification Documents',
          style: TextStyle(
              color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        Text(
          'Attach document proof (PDF, JPG, PNG) to confirm landlord authorization.',
          style: TextStyle(color: Colors.grey[400], fontSize: 13),
        ),
        const SizedBox(height: 14),

        // Document Type Selector Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: docTypes.map((type) {
              final isSelected = _selectedDocType == type;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(
                    type,
                    style: TextStyle(
                      color: isSelected ? Colors.black : Colors.grey[300],
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: Colors.white,
                  backgroundColor: AppColors.surfaceContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: isSelected
                          ? Colors.white
                          : Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  onSelected: (val) {
                    if (val) setState(() => _selectedDocType = type);
                  },
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // Upload Button
        OutlinedButton.icon(
          onPressed: (_uploadingDocument || _analyzingDocument)
              ? null
              : _pickVerificationDocument,
          icon: _uploadingDocument
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.upload_file_rounded, size: 18),
          label: Text(_uploadingDocument
              ? 'Uploading Document...'
              : 'Attach $_selectedDocType'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),

        // Analyzing spinner
        if (_analyzingDocument) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              const SizedBox(
                width: 14, height: 14,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppColors.verified),
              ),
              const SizedBox(width: 8),
              Text(
                'AI analyzing document...',
                style: TextStyle(color: Colors.grey[400], fontSize: 12),
              ),
            ],
          ),
        ],

        // Document List Cards
        if (_documentUrls.isNotEmpty) ...[
          const SizedBox(height: 14),
          Column(
            children: _documentUrls.asMap().entries.map((entry) {
              final idx = entry.key;
              final url = entry.value;
              final docTitle = PropertyDocumentService.titleFor(url,
                  label: _documentLabels[url]);
              final result = idx < _docResults.length ? _docResults[idx] : null;

              // Colour-coded result display
              Color chipColor;
              Color chipBg;
              IconData chipIcon;
              String chipLabel;
              if (result == null || result.riskLevel == DocRiskLevel.pendingReview) {
                chipColor = Colors.grey;
                chipBg = Colors.white10;
                chipIcon = Icons.hourglass_empty_rounded;
                chipLabel = 'Pending admin review';
              } else if (result.riskLevel == DocRiskLevel.verified) {
                chipColor = AppColors.verified;
                chipBg = AppColors.verified;
                chipIcon = Icons.verified_rounded;
                chipLabel = 'AI verified — looks authentic';
              } else {
                // flagged
                chipColor = AppColors.warning;
                chipBg = AppColors.warning;
                chipIcon = Icons.warning_amber_rounded;
                chipLabel = result.flags.isEmpty
                    ? 'Flagged — admin review'
                    : 'Flagged: ${result.flagsReadable}';
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: chipBg.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.description_rounded,
                            color: AppColors.skyBlue, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            docTitle,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.bold),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded,
                              color: Colors.grey, size: 18),
                          onPressed: () => _removeVerificationDocument(idx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    // AI result chip
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: chipBg.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: chipBg.withValues(alpha: 0.35)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(chipIcon, size: 12, color: chipColor),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              chipLabel,
                              style: TextStyle(
                                  color: chipColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Name extracted by AI
                    if (result?.extractedName != null &&
                        result!.extractedName!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Name on doc: ${result.extractedName}',
                        style: TextStyle(
                            color: Colors.grey[500], fontSize: 10),
                      ),
                    ],
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Future<void> _pickVerificationDocument() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      Uint8List? bytes = file.bytes;

      // On Android / Desktop / iOS, file.bytes may be null; read from file.path
      if (bytes == null && file.path != null && file.path!.isNotEmpty) {
        final ioFile = File(file.path!);
        if (await ioFile.exists()) {
          bytes = await ioFile.readAsBytes();
        }
      }

      if (bytes == null || bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Unable to read selected file. Please pick a valid image or PDF.'),
            backgroundColor: AppColors.warningAccent,
          ));
        }
        return;
      }

      if (!mounted) return;

      // ── Phase 1: Tier 1 client-side checks ──────────────────────────────
      setState(() => _uploadingDocument = true);

      final tier1 = await DocVerificationService.runTier1(
        bytes: bytes,
        fileName: file.name,
        declaredDocType: _selectedDocType,
      );

      if (!mounted) return;

      if (tier1.isHardRejected) {
        setState(() => _uploadingDocument = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Document rejected: ${tier1.tier1RejectionReason}'),
          backgroundColor: AppColors.destructive,
          duration: const Duration(seconds: 5),
        ));
        return;
      }

      // ── Phase 2: Upload to private storage ───────────────────────────────
      // The server keeps the file where only an admin can read it and returns a
      // reference. A failed upload throws, so a document the server never
      // received is never added to the listing.
      final docRef = await PropertyDocumentService.upload(
        bytes: bytes,
        fileName: file.name,
        docTypeLabel: _selectedDocType,
      );

      if (!mounted) return;

      setState(() {
        _documentUrls.add(docRef);
        _documentLabels[docRef] = _selectedDocType;
        _docResults.add(tier1); // show tier1 result while Tier 2 runs
        _uploadingDocument = false;
        _analyzingDocument = true;
      });

      // ── Phase 3: Tier 2 Gemini AI analysis ──────────────────────────────
      final currentUser = fb_auth.FirebaseAuth.instance.currentUser;
      final tier2 = await DocVerificationService.runTier2(
        imageBytes: bytes,
        declaredDocType: _selectedDocType,
        landlordName: currentUser?.displayName,
      );

      if (!mounted) return;
      final idx = _documentUrls.length - 1;
      setState(() {
        if (idx < _docResults.length) {
          _docResults[idx] = tier2;
        }
        _analyzingDocument = false;
      });
    } catch (e) {
      debugPrint('Error uploading document: $e');
      if (mounted) {
        setState(() {
          _uploadingDocument = false;
          _analyzingDocument = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Upload failed: $e'),
          backgroundColor: AppColors.destructive,
        ));
      }
    }
  }

  void _removeVerificationDocument(int index) {
    if (index >= 0 && index < _documentUrls.length) {
      setState(() {
        _documentLabels.remove(_documentUrls.removeAt(index));
        if (index < _docResults.length) _docResults.removeAt(index);
      });
    }
  }
}
