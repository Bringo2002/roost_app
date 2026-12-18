// ignore_for_file: invalid_use_of_protected_member
//
// Location step: GPS capture and the neighbourhood suggestion.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _LocationSection on _AddPropertyPageState {
  // ── Location ──────────────────────────────────────────────────────────

  Future<void> _captureLocation() async {
    if (_checkingGps) return;
    setState(() => _checkingGps = true);
    try {
      final position = await LocationService.getVerificationPosition();
      if (position == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  "Couldn't get your location. Make sure location access is allowed for Roost, then try again.")),
        );
        return;
      }
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _locationConfirmed = true;
        _gpsVerified = false;
      });
      // Suggest the area before saving: the server checks the listing's
      // address against this very position, so an empty or unfindable address
      // would fail verification.
      await _applyAreaSuggestion(position);
      try {
        final id = await _persist(_buildPayload(status: _progressStatus));
        if (id != null) {
          final verified = await ApiService.post(
              '/api/properties/$id/verify-gps',
              LocationService.verificationPayload(position));
          // The response is the full owner view, so take the verification
          // state from it rather than just flipping a local flag.
          _adoptVerification(Property.fromJson(
                  Map<String, dynamic>.from(verified as Map))
              .verification);
          if (mounted) setState(() => _gpsVerified = true);
        }
      } catch (e) {
        // _gpsVerified stays false, which is already reflected in the
        // UI (unverified badge) -- log for diagnosability, but don't
        // interrupt the flow with a second error on top of the location
        // fetch above; the user can just retry the confirm action.
        debugPrint('AddPropertyPage: GPS verification failed: $e');
        if (mounted) {
          // Show the backend's own reason: "make sure you're at the
          // property" is the wrong advice for an address it couldn't find.
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(gpsVerificationFailureMessage(e)),
              duration: const Duration(seconds: 8),
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _checkingGps = false);
    }
  }

  // ── Area suggestion ───────────────────────────────────────────────────

  /// On arriving at the Location step, suggests the area from the phone's
  /// position, but only when location is already allowed (it never asks for
  /// permission here; the "use my location" button does that) and the field is
  /// still empty.
  Future<void> _suggestAreaOnEntry() async {
    if (_areaLookupStarted || _locationCtrl.text.trim().isNotEmpty) return;
    _areaLookupStarted = true;
    final status = await LocationService.checkPermissionStatus();
    if (status != LocationPermissionStatus.granted) return;
    final position = await LocationService.getCurrentPosition()
        .timeout(const Duration(seconds: 10), onTimeout: () => null);
    if (position == null || !mounted) return;
    await _applyAreaSuggestion(position);
  }

  /// Writes the area at [position] into the location field when that is safe
  /// (see [shouldApplyAreaSuggestion]); the lister can edit it freely.
  Future<void> _applyAreaSuggestion(Position position) async {
    final area = await LocationService.listingAreaAt(position);
    if (area == null || !mounted) return;
    if (!shouldApplyAreaSuggestion(
      currentText: _locationCtrl.text,
      previousSuggestion: _suggestedLocation,
    )) {
      return;
    }
    setState(() {
      _suggestedLocation = area;
      _locationCtrl.text = area;
      _locationCtrl.selection = TextSelection.collapsed(offset: area.length);
      _errors.remove('locationText');
    });
  }

  // ─────────────────────────────────────────────────────────────────────
  // STEP 2 — Location
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildLocationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          stepNumber: 3,
          title: 'Location',
          subtitle:
              'Neighbourhood + GPS confirmation earns your Verified badge',
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _locationCtrl,
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration(
              'Neighbourhood / street (e.g. Westlands, Main St)',
              errorText: _errors['locationText'],
              prefixIcon: const Icon(Icons.location_on_outlined,
                  color: Colors.white38, size: 18)),
          onChanged: (_) {
            _clearError('locationText');
            // Rebuild so the "suggested" note goes away as soon as it's edited.
            if (_suggestedLocation != null) setState(() {});
          },
        ),
        if (_showingAreaSuggestion)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                const Icon(Icons.near_me_outlined,
                    size: 13, color: Colors.white54),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Suggested from your location. Edit it if the property '
                    'is somewhere else.',
                    style: TextStyle(color: Colors.grey[400], fontSize: 11),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 20),
        if (!_locationConfirmed)
          _GpsPromptCard(
            hasError: _errors.containsKey('gps'),
            isChecking: _checkingGps,
            onTap: _captureLocation,
          )
        else
          _GpsConfirmedCard(
            latitude: _latitude!,
            longitude: _longitude!,
            verified: _gpsVerified,
            isChecking: _checkingGps,
            onUpdate: _captureLocation,
          ),
        const SizedBox(height: 24),
        _buildVerificationChecklistCard(),
        const SizedBox(height: 20),
        _buildDocumentUploadSection(),
      ],
    );
  }
}
