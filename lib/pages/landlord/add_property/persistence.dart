// ignore_for_file: invalid_use_of_protected_member
//
// Building the request payload and saving drafts.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _Persistence on _AddPropertyPageState {
  // ── Persistence ────────────────────────────────────────────────────────

  Map<String, dynamic> _buildPayload({required String status}) {
    final rawPhone = _phoneCtrl.text.trim();
    final dialCode = CountryService.config.dialCode;
    final fullPhone = rawPhone.isEmpty
        ? ''
        : (rawPhone.startsWith('+') ? rawPhone : '$dialCode$rawPhone');
    final depText = _depositCtrl.text.trim();

    return {
      'title': _titleCtrl.text.trim(),
      'buildingName': _buildingNameCtrl.text.trim().isEmpty
          ? null
          : _buildingNameCtrl.text.trim(),
      'location': _locationCtrl.text.trim(),
      'price': double.tryParse(_priceCtrl.text.trim()) ?? 0.0,
      'deposit': depText.isEmpty ? null : depText,
      'bedrooms': _bedrooms,
      'bathrooms': _bathrooms,
      'houseType': _houseType,
      'type': 'RENTAL',
      'available': _isEditing ? widget.editingProperty!.available : true,
      'verified': _isEditing ? widget.editingProperty!.verified : false,
      'landlordPhone': fullPhone,
      'description': _descriptionCtrl.text.trim(),
      if (_imageUrls.isNotEmpty) 'imageUrl': _imageUrls.first,
      'imageUrls': _imageUrls,
      'videoUrl': _videoUrl,
      'latitude': _latitude,
      'longitude': _longitude,
      'furnished': _amenityState['furnished'] ?? false,
      'parking': _amenityState['parking'] ?? false,
      'wifi': _amenityState['wifi'] ?? false,
      'water': _amenityState['water'] ?? true,
      'security': _amenityState['security'] ?? true,
      'balcony': _amenityState['balcony'] ?? false,
      'petFriendly': _amenityState['petFriendly'] ?? false,
      'ac': _amenityState['ac'] ?? false,
      'heating': _amenityState['heating'] ?? false,
      'laundry': _amenityState['laundry'] ?? false,
      'dstv': _amenityState['dstv'] ?? false,
      'fence': _amenityState['fence'] ?? false,
      'intercom': _amenityState['intercom'] ?? false,
      'elevator': _amenityState['elevator'] ?? false,
      'caretaker': _amenityState['caretaker'] ?? false,
      'rooftop': _amenityState['rooftop'] ?? false,
      'garden': _amenityState['garden'] ?? false,
      'storage': _amenityState['storage'] ?? false,
      'pool': _amenityState['pool'] ?? false,
      'gym': _amenityState['gym'] ?? false,
      'playArea': _amenityState['playArea'] ?? false,
      'cleaning': _amenityState['cleaning'] ?? false,
      'garbage': _amenityState['garbage'] ?? false,
      'wheelchair': _amenityState['wheelchair'] ?? false,
      'solar': _amenityState['solar'] ?? false,
      'generator': _amenityState['generator'] ?? false,
      'moveInDate': 'Immediate',
      'country': CountryService.config.code,
      'status': status,
      'customAmenities': _customAmenities,
      'depositMonths': _depositMonths,
      'deposit_months': _depositMonths,
      'waterFee': _parseFeeInput(_waterFeeCtrl),
      'water_fee': _parseFeeInput(_waterFeeCtrl),
      'garbageFee': _parseFeeInput(_garbageFeeCtrl),
      'garbage_fee': _parseFeeInput(_garbageFeeCtrl),
      'serviceCharge': _parseFeeInput(_serviceChargeCtrl),
      'service_charge': _parseFeeInput(_serviceChargeCtrl),
      'electricityType': _electricityType,
      'electricity_type': _electricityType,
      'managerRole': _managerRole,
      if (_managerRole != 'LANDLORD')
        'caretakerName': _caretakerNameCtrl.text.trim(),
      if (_managerRole != 'LANDLORD')
        'caretakerPhone': _formatPhone(_caretakerPhoneCtrl.text.trim()),
      'caretakerLivesOnSite': _caretakerLivesOnSite,
      'documentUrls': _documentUrls,
      'landlordEndorsed': false,
      if (_ownerNameCtrl.text.trim().isNotEmpty)
        'ownerVerifyName': _ownerNameCtrl.text.trim(),
      if (_ownerPhoneCtrl.text.trim().isNotEmpty)
        'ownerVerifyPhone': _formatPhone(_ownerPhoneCtrl.text.trim()),
      if (_ownerPhoneCtrl.text.trim().isNotEmpty)
        'endorsementToken': _generateToken(),
    };
  }

  double _parseFeeInput(TextEditingController controller) {
    final raw = controller.text.replaceAll(',', '').replaceAll(' ', '').trim();
    if (raw.isEmpty) return 0.0;
    return double.tryParse(raw) ?? 0.0;
  }

  String _formatPhone(String raw) {
    if (raw.isEmpty) return '';
    final dialCode = CountryService.config.dialCode;
    return raw.startsWith('+') ? raw : '$dialCode$raw';
  }

  /// Generates a simple 32-char hex token for endorsement links.
  String _generateToken() {
    final rng = math.Random.secure();
    return List.generate(32, (_) => rng.nextInt(16).toRadixString(16)).join();
  }

  /// [payload] reduced to what the lister typed or chose. The status is set by
  /// the action taken and the endorsement token is random on every build, so
  /// neither says whether the form changed.
  String _formSnapshot(Map<String, dynamic> payload) => jsonEncode(
        Map<String, dynamic>.of(payload)
          ..remove('status')
          ..remove('endorsementToken'),
      );

  Future<int?> _persist(Map<String, dynamic> payload) async {
    final saved = await PropertyDraftService.saveDraft(
      _draftId,
      payload,
      clientRequestId: _clientRequestId,
    );
    _draftId = saved.id;
    _savedListing = saved.listing;
    // What was sent, not what the form holds now: it may have changed since.
    _savedForm = _formSnapshot(payload);
    _adoptVerification(saved.verification);
    return _draftId;
  }

  /// Takes the backend's word for what is verified. Saving can clear a
  /// verification (editing the address or moving the pin does), and the
  /// wizard must not keep showing it as done.
  void _adoptVerification(PropertyVerification? verification) {
    if (verification == null || !mounted) return;
    setState(() {
      _verification = verification;
      _gpsVerified = verification.onSite == OnSiteState.passed;
    });
  }

  void _autosaveDraft() async {
    // Saving a listing that is not a draft changes what renters see, so that
    // waits for the lister to ask.
    if (!_savesAsDraft) return;
    if (_titleCtrl.text.trim().isEmpty && _imageUrls.isEmpty && !_isEditing) {
      return;
    }
    if (_autosaving) return;
    if (mounted) setState(() => _autosaving = true);
    try {
      await _persist(_buildPayload(status: _progressStatus));
    } catch (e) {
      debugPrint('AddPropertyPage: autosave failed: $e');
      // Silence reads as saved, and leaving the wizard would lose the work.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                'Could not save your progress. Tap Save Draft to try again.')),
      );
    } finally {
      if (mounted) setState(() => _autosaving = false);
    }
  }

  Future<bool> _ensurePhoneVerified() async {
    try {
      final me = await ApiService.get('/api/users/me');
      if (me['phoneVerified'] == true) return true;
    } catch (e) {
      debugPrint('AddPropertyPage: failed to check phone verification status: $e');
      // A failed check says nothing about the number, so don't send someone
      // who may already be verified off to verify it again.
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Could not publish. Check your connection and try again.')),
        );
      }
      return false;
    }
    if (!mounted) return false;
    final verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const PhoneVerificationPage()),
    );
    return verified == true;
  }
}
