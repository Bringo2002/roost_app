// ignore_for_file: invalid_use_of_protected_member
//
// Photos step and the photo/video upload it drives.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _PhotosSection on _AddPropertyPageState {
  // ── Photos / Video ────────────────────────────────────────────────────

  Future<void> _pickFromGallery() async {
    final remaining = _maxPhotos - _imageUrls.length;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Maximum $_maxPhotos photos per listing')),
      );
      return;
    }
    setState(() => _uploadingPhotos = true);
    try {
      final files = await _picker.pickMultiImage();
      if (files.isEmpty) return;
      final toUpload = files.take(remaining).toList();
      if (files.length > remaining && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text('Only added $remaining — maximum $_maxPhotos photos')),
        );
      }
      await _uploadPhotos(toUpload);
    } finally {
      if (mounted) setState(() => _uploadingPhotos = false);
    }
  }

  Future<void> _takePhoto() async {
    setState(() => _uploadingPhotos = true);
    try {
      while (_imageUrls.length < _maxPhotos) {
        final file = await _picker.pickImage(source: ImageSource.camera);
        if (file == null) return;
        await _uploadPhotos([file]);
        if (!mounted) return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Maximum $_maxPhotos photos per listing')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingPhotos = false);
    }
  }

  Future<void> _uploadPhotos(List<XFile> files) async {
    setState(() {
      _uploadDone = 0;
      _uploadTotal = files.length;
    });
    for (final file in files) {
      try {
        // 1. Read raw bytes from disk
        final raw = await file.readAsBytes();

        // 2. Compress client-side — reduces a 12 MB raw photo to ~4 MB
        //    at 4096 px / 90% quality with no visible quality loss
        final compressed = await _compressImage(raw);

        // 3. Compute SHA-256 of compressed bytes for dedup check
        final contentHash = sha256.convert(compressed).toString();

        // 4. Obtain presigned URL (or dedup hit) from the backend.
        final presign = await ApiService.requestPresignedUpload(
          'photo',
          sizeBytes: compressed.length,
          contentHash: contentHash,
        );

        if (presign.existing) {
          // Dedup hit — same file already exists in R2, skip upload
          if (mounted) setState(() => _imageUrls.add(presign.publicUrl));
          continue;
        }

        // 5. Upload directly to R2 — backend not involved in the transfer
        final response = await http.put(
          Uri.parse(presign.uploadUrl),
          headers: {'Content-Type': 'image/jpeg'},
          body: compressed,
        );
        if (response.statusCode != 200) {
          ApiErrorReporting.reportExternalStatus(
            'PUT',
            '/r2/photo-upload',
            'HTTP ${response.statusCode}',
            StackTrace.current,
          );
          throw Exception('R2 rejected upload (HTTP ${response.statusCode})');
        }

        // 6. Record the permanent public URL
        if (mounted) setState(() => _imageUrls.add(presign.publicUrl));

        // 7. Register the hash for future dedup (fire-and-forget)
        ApiService.confirmUpload(
          contentHash: contentHash,
          publicUrl: presign.publicUrl,
          key: presign.key,
          contentType: 'image/jpeg',
          sizeBytes: compressed.length,
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('A photo failed to upload: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _uploadDone++);
      }
    }
  }

  /// Compresses a JPEG image so its longest edge is at most 4096 px, at 90%
  /// quality. This eliminates unnecessary bandwidth for raw camera output
  /// (often 8–12 MP+) while preserving quality well beyond what any screen
  /// can display — including full-screen pinch-to-zoom.
  ///
  /// Images already smaller than 4096 px on both edges are re-encoded at 90%
  /// quality for consistent output.
  ///
  /// EXIF metadata (including GPS) is stripped for privacy.
  Future<Uint8List> _compressImage(Uint8List bytes) async {
    // Decode source dimensions to calculate correct aspect-ratio targets.
    // flutter_image_compress's minWidth/minHeight scale by
    // min(src/target) which would cap the SHORT edge, not the long one.
    // We compute explicit targets so the LONGEST edge is capped at 4096.
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final srcWidth = frame.image.width;
    final srcHeight = frame.image.height;
    frame.image.dispose();
    codec.dispose();

    const int maxEdge = 4096;
    int targetWidth;
    int targetHeight;

    if (srcWidth <= maxEdge && srcHeight <= maxEdge) {
      // Already within bounds — just re-encode at 90% quality.
      targetWidth = srcWidth;
      targetHeight = srcHeight;
    } else if (srcWidth >= srcHeight) {
      // Landscape: cap width at 4096, scale height proportionally.
      targetWidth = maxEdge;
      targetHeight = (srcHeight * maxEdge / srcWidth).round();
    } else {
      // Portrait: cap height at 4096, scale width proportionally.
      targetHeight = maxEdge;
      targetWidth = (srcWidth * maxEdge / srcHeight).round();
    }

    final result = await FlutterImageCompress.compressWithList(
      bytes,
      minWidth: targetWidth,
      minHeight: targetHeight,
      quality: 90,
      format: CompressFormat.jpeg,
      keepExif: false, // strip GPS/EXIF for privacy
    );

    // compressWithList returns an empty list on failure — reject it so the
    // caller’s error path reports the failed photo rather than uploading
    // a zero-byte object.
    if (result.isEmpty) {
      throw Exception('Image compression failed (empty result)');
    }
    return result;
  }

  Future<void> _pickVideo(ImageSource source) async {
    setState(() => _uploadingVideo = true);
    try {
      final file = await _picker.pickVideo(
        source: source,
        maxDuration: const Duration(minutes: 30),
      );
      if (file == null) return;

      // maxDuration only limits captured video (camera), not gallery picks.
      // Enforce the 30-minute cap for gallery-sourced videos explicitly.
      if (source == ImageSource.gallery) {
        final controller = VideoPlayerController.file(File(file.path));
        try {
          await controller.initialize();
          final duration = controller.value.duration;
          if (duration > const Duration(minutes: 30)) {
            throw Exception(
              'Video is too long (${duration.inMinutes} min). Maximum is 30 minutes.',
            );
          }
        } finally {
          await controller.dispose();
        }
      }

      // Detect file format from extension. iOS camera and gallery can return
      // QuickTime/MOV files, which have a different container than MP4.
      // Only MP4 and MOV are accepted; both use ISO BMFF and are broadly
      // compatible with web/mobile players.
      final ext = file.path.split('.').last.toLowerCase();
      final String contentType;
      if (ext == 'mp4' || ext == 'm4v') {
        contentType = 'video/mp4';
      } else if (ext == 'mov') {
        contentType = 'video/quicktime';
      } else {
        throw Exception(
          'Unsupported video format (.$ext). Please use MP4 or MOV.',
        );
      }

      // Compute SHA-256 of the video file for dedup. Videos are streamed
      // for the upload, but we need the hash upfront. For files under ~50 MB
      // this is fast; for larger files the hash time is negligible vs upload.
      final videoFile = File(file.path);
      final fileLength = await videoFile.length();
      final videoBytes = await videoFile.readAsBytes();
      final contentHash = sha256.convert(videoBytes).toString();

      // Request presigned URL (or dedup hit) from the backend.
      // The URL is signed for this content type, so it must be the one the PUT
      // below sends: an iPhone's .mov would otherwise be rejected as 403.
      final presign = await ApiService.requestPresignedUpload(
        'video',
        sizeBytes: fileLength,
        contentHash: contentHash,
        contentType: contentType,
      );

      if (presign.existing) {
        // Dedup hit — same video already exists in R2
        if (mounted) setState(() => _videoUrl = presign.publicUrl);
        return;
      }

      // Stream the file to R2 instead of keeping the full bytes in memory
      // for the upload. We already have videoBytes for the hash, but
      // StreamedRequest avoids a second copy in the HTTP client.
      final request = http.StreamedRequest('PUT', Uri.parse(presign.uploadUrl));
      request.headers['Content-Type'] = contentType;
      request.contentLength = fileLength;

      videoFile.openRead().listen(
        request.sink.add,
        onDone: () => request.sink.close(),
        onError: (e) => request.sink.addError(e),
      );

      final streamedResponse = await request.send();
      if (streamedResponse.statusCode != 200) {
        ApiErrorReporting.reportExternalStatus(
          'PUT',
          '/r2/video-upload',
          'HTTP ${streamedResponse.statusCode}',
          StackTrace.current,
        );
        throw Exception(
          'R2 rejected video upload (HTTP ${streamedResponse.statusCode})',
        );
      }

      if (mounted) setState(() => _videoUrl = presign.publicUrl);

      // Register the hash for future dedup (fire-and-forget)
      ApiService.confirmUpload(
        contentHash: contentHash,
        publicUrl: presign.publicUrl,
        key: presign.key,
        contentType: contentType,
        sizeBytes: fileLength,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Video upload failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingVideo = false);
    }
  }

  void _removeVideo() => setState(() => _videoUrl = null);

  void _removePhoto(String url) => setState(() => _imageUrls.remove(url));

  // ─────────────────────────────────────────────────────────────────────
  // STEP 0 — Photos
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildPhotosStep() {
    final hasMin = _imageUrls.length >= _minPhotos;
    final progress = _uploadTotal > 0 ? _uploadDone / _uploadTotal : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          stepNumber: 1,
          title: 'Property Photos',
          subtitle: 'Clear, bright shots get 3× more inquiries',
        ),
        const SizedBox(height: 20),

        // Status pill
        AnimatedContainer(
          duration: const Duration(milliseconds: 400),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: (hasMin ? AppColors.landlordAccent : AppColors.warning)
                .withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: (hasMin ? AppColors.landlordAccent : AppColors.warning)
                  .withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                hasMin
                    ? Icons.check_circle_outline
                    : Icons.photo_camera_outlined,
                size: 14,
                color: hasMin ? AppColors.landlordAccent : AppColors.warning,
              ),
              const SizedBox(width: 7),
              Text(
                hasMin
                    ? '${_imageUrls.length} photos added ✓'
                    : '${_imageUrls.length}/$_minPhotos photos — add ${_minPhotos - _imageUrls.length} more',
                style: TextStyle(
                  color: hasMin ? AppColors.landlordAccent : AppColors.warning,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // Upload action tiles
        if (!_uploadingPhotos)
          Row(
            children: [
              Expanded(
                child: _ActionTile(
                  icon: Icons.camera_alt_outlined,
                  label: 'Camera',
                  onTap: _takePhoto,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionTile(
                  icon: Icons.photo_library_outlined,
                  label: 'Gallery',
                  onTap: _pickFromGallery,
                ),
              ),
            ],
          ),

        // Upload progress
        if (_uploadingPhotos) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white70),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Uploading $_uploadDone of $_uploadTotal…',
                      style: TextStyle(color: Colors.grey[300], fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: AppColors.surfaceContainerHigh,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Colors.white),
                    minHeight: 4,
                  ),
                ),
              ],
            ),
          ),
        ],

        // Empty drop-zone
        if (_imageUrls.isEmpty && !_uploadingPhotos) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: _errors.containsKey('photos')
                    ? AppColors.destructive.withValues(alpha: 0.6)
                    : AppColors.surfaceContainerHigh,
                width: 1.5,
                strokeAlign: BorderSide.strokeAlignInside,
              ),
            ),
            child: Column(
              children: [
                Icon(Icons.add_a_photo_outlined,
                    color: Colors.grey[600], size: 32),
                const SizedBox(height: 14),
                const Text(
                  'No photos yet',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Text(
                  'Natural light & landscape shots of\neach room get the most views',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Colors.grey[500], fontSize: 12.5, height: 1.4),
                ),
                if (_errors.containsKey('photos')) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errors['photos']!,
                    style: const TextStyle(
                        color: AppColors.destructive,
                        fontSize: 12,
                        fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
        ],

        // Photo grid
        if (_imageUrls.isNotEmpty) ...[
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: _imageUrls.length,
            itemBuilder: (context, index) {
              final url = _imageUrls[index];
              return TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutBack,
                builder: (context, value, child) => Opacity(
                  opacity: value.clamp(0.0, 1.0),
                  child:
                      Transform.scale(scale: 0.8 + (0.2 * value), child: child),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: url,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          color: AppColors.surfaceContainer,
                        ),
                        errorWidget: (_, __, ___) => Container(
                          color: AppColors.surfaceContainer,
                          child: const Icon(Icons.broken_image_outlined,
                              color: Colors.grey),
                        ),
                      ),
                    ),
                    if (index == 0)
                      Positioned(
                        left: 4,
                        top: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: Colors.black87,
                              borderRadius: BorderRadius.circular(6)),
                          child: const Text('Cover',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                    Positioned(
                      right: 4,
                      top: 4,
                      child: GestureDetector(
                        onTap: () => _removePhoto(url),
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                              color: Colors.black87, shape: BoxShape.circle),
                          child: const Icon(Icons.close,
                              color: Colors.white, size: 13),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],

        // Divider + video section
        const SizedBox(height: 28),
        const Divider(color: Colors.white12),
        const SizedBox(height: 16),
        Row(
          children: [
            const Icon(Icons.videocam_outlined,
                color: Colors.white54, size: 18),
            const SizedBox(width: 8),
            const Text('Walkthrough Video',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                  color: Colors.white12,
                  borderRadius: BorderRadius.circular(4)),
              child: const Text('Optional',
                  style: TextStyle(
                      color: Colors.white54,
                      fontSize: 11,
                      fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'A short walkthrough helps renters picture the space',
          style: TextStyle(color: Colors.grey[500], fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        if (_uploadingVideo)
          Row(children: [
            const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white)),
            const SizedBox(width: 10),
            Text('Uploading video…',
                style: TextStyle(color: Colors.grey[400], fontSize: 13)),
          ])
        else if (_videoUrl != null)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.surfaceContainerHigh),
            ),
            child: Row(children: [
              const Icon(Icons.videocam, color: Colors.white70),
              const SizedBox(width: 12),
              const Expanded(
                  child: Text('Video attached',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600))),
              GestureDetector(
                  onTap: _removeVideo,
                  child: const Icon(Icons.close, color: Colors.grey, size: 20)),
            ]),
          )
        else
          Row(children: [
            Expanded(
                child: _ActionTile(
                    icon: Icons.videocam_outlined,
                    label: 'Record',
                    onTap: () => _pickVideo(ImageSource.camera))),
            const SizedBox(width: 12),
            Expanded(
                child: _ActionTile(
                    icon: Icons.video_library_outlined,
                    label: 'Gallery',
                    onTap: () => _pickVideo(ImageSource.gallery))),
          ]),
        const SizedBox(height: 8),
      ],
    );
  }
}
