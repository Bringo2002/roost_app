// ignore_for_file: invalid_use_of_protected_member
//
// Review step, and the values it summarises.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _ReviewSection on _AddPropertyPageState {
  String _buildManagementReviewValue() {
    if (_managerRole == 'LANDLORD') return 'Direct Owner';
    final role = _managerRole == 'CARETAKER' ? 'Caretaker' : 'Agent';
    final name = _caretakerNameCtrl.text.trim();
    final parts = <String>['$role: $name'];
    if (_managerRole == 'CARETAKER' && _caretakerLivesOnSite) {
      parts.add('Lives on-site');
    }
    final ownerName = _ownerNameCtrl.text.trim();
    if (ownerName.isNotEmpty) {
      parts.add('Owner: $ownerName (pending endorsement)');
    }
    if (_noViewingFeePledge) {
      parts.add('Free viewings pledged');
    }
    return parts.join(' | ');
  }

  Property _buildPreviewProperty() {
    final rawPhone = _phoneCtrl.text.trim();
    final dialCode = CountryService.config.dialCode;
    final fullPhone = rawPhone.isEmpty
        ? ''
        : (rawPhone.startsWith('+') ? rawPhone : '$dialCode$rawPhone');

    return Property(
      title: _titleCtrl.text.trim(),
      buildingName: _buildingNameCtrl.text.trim().isEmpty
          ? null
          : _buildingNameCtrl.text.trim(),
      description: _descriptionCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      price: double.tryParse(_priceCtrl.text.trim()) ?? 0.0,
      bedrooms: _bedrooms,
      bathrooms: _bathrooms,
      type: 'RENTAL',
      houseType: _houseType,
      landlordPhone: fullPhone,
      available: _isEditing ? widget.editingProperty!.available : true,
      verified:
          _isEditing ? widget.editingProperty!.verified : _isEarnedVerified,
      gpsVerified: _gpsVerified,
      documentVerified: _verification?.documents == DocumentsState.accepted,
      documentUrls: _documentUrls,
      imageUrl: _imageUrls.isNotEmpty ? _imageUrls.first : null,
      imageUrls: _imageUrls,
      videoUrl: _videoUrl,
      latitude: _latitude,
      longitude: _longitude,
      furnished: _amenityState['furnished'] ?? false,
      parking: _amenityState['parking'] ?? false,
      water: _amenityState['water'] ?? true,
      wifi: _amenityState['wifi'] ?? false,
      security: _amenityState['security'] ?? true,
      balcony: _amenityState['balcony'] ?? false,
      petFriendly: _amenityState['petFriendly'] ?? false,
      ac: _amenityState['ac'] ?? false,
      heating: _amenityState['heating'] ?? false,
      laundry: _amenityState['laundry'] ?? false,
      dstv: _amenityState['dstv'] ?? false,
      fence: _amenityState['fence'] ?? false,
      intercom: _amenityState['intercom'] ?? false,
      elevator: _amenityState['elevator'] ?? false,
      caretaker: _amenityState['caretaker'] ?? false,
      rooftop: _amenityState['rooftop'] ?? false,
      garden: _amenityState['garden'] ?? false,
      storage: _amenityState['storage'] ?? false,
      pool: _amenityState['pool'] ?? false,
      gym: _amenityState['gym'] ?? false,
      playArea: _amenityState['playArea'] ?? false,
      cleaning: _amenityState['cleaning'] ?? false,
      garbage: _amenityState['garbage'] ?? false,
      wheelchair: _amenityState['wheelchair'] ?? false,
      solar: _amenityState['solar'] ?? false,
      generator: _amenityState['generator'] ?? false,
      deposit:
          _depositCtrl.text.trim().isEmpty ? null : _depositCtrl.text.trim(),
      moveInDate: 'Immediate',
      country: CountryService.config.code,
      customAmenities: _customAmenities,
      managerRole: _managerRole,
      caretakerName:
          _managerRole != 'LANDLORD' ? _caretakerNameCtrl.text.trim() : null,
      caretakerPhone: _managerRole != 'LANDLORD'
          ? _formatPhone(_caretakerPhoneCtrl.text.trim())
          : null,
      caretakerLivesOnSite: _caretakerLivesOnSite,
      ownerVerifyName: _ownerNameCtrl.text.trim().isEmpty
          ? null
          : _ownerNameCtrl.text.trim(),
      ownerVerifyPhone: _ownerPhoneCtrl.text.trim().isEmpty
          ? null
          : _formatPhone(_ownerPhoneCtrl.text.trim()),
      depositMonths: _depositMonths,
      waterFee: _parseFeeInput(_waterFeeCtrl),
      garbageFee: _parseFeeInput(_garbageFeeCtrl),
      serviceCharge: _parseFeeInput(_serviceChargeCtrl),
      electricityType: _electricityType,
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // STEP 5 — Review
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildReviewStep() {
    final selectedStandard = kAmenityOptions
        .where((a) => _amenityState[a.key] == true)
        .map((a) => a.label);
    final selected = [...selectedStandard, ..._customAmenities];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          stepNumber: 6,
          title: 'Review Your Listing',
          subtitle: 'Everything looks right? Hit publish!',
        ),
        const SizedBox(height: 16),

        // Live preview card
        IgnorePointer(
          child: PropertyCard(
            property: _buildPreviewProperty(),
            margin: EdgeInsets.zero,
          ),
        ),

        const SizedBox(height: 24),

        _ReviewRow(
          icon: Icons.photo_library_outlined,
          title: 'Photos',
          value:
              '${_imageUrls.length} photo${_imageUrls.length == 1 ? '' : 's'} added',
          isOk: _imageUrls.length >= _minPhotos,
          onEdit: () => _jumpToStep(0),
        ),
        _ReviewRow(
          icon: Icons.home_outlined,
          title: 'Basics',
          value:
              '${_houseTypeLabels[_houseType] ?? _houseType} · ${CountryService.pricePerMonth(double.tryParse(_priceCtrl.text.trim()) ?? 0)}\n$_bedrooms bed · $_bathrooms bath',
          isOk: _titleCtrl.text.trim().isNotEmpty &&
              (double.tryParse(_priceCtrl.text.trim()) ?? 0) > 0,
          onEdit: () => _jumpToStep(1),
        ),
        _ReviewRow(
          icon: Icons.location_on_outlined,
          title: 'Location',
          value: _locationCtrl.text.trim().isEmpty
              ? '(not set)'
              : _locationCtrl.text.trim(),
          badge: _gpsVerified ? 'GPS verified' : null,
          badgeColor: _gpsVerified ? AppColors.landlordAccent : null,
          isOk: _locationConfirmed && _locationCtrl.text.trim().isNotEmpty,
          onEdit: () => _jumpToStep(2),
        ),
        _ReviewRow(
          icon: Icons.check_circle_outline,
          title: 'Amenities',
          value: selected.isEmpty ? 'None selected' : selected.join(' · '),
          isOk: true,
          onEdit: () => _jumpToStep(3),
        ),
        _ReviewRow(
          icon: Icons.phone_outlined,
          title: 'Contact',
          value: _phoneCtrl.text.trim().isEmpty
              ? '(no phone)'
              : _phoneCtrl.text.trim(),
          isOk: _phoneCtrl.text.trim().isNotEmpty,
          onEdit: () => _jumpToStep(4),
        ),
        _ReviewRow(
          icon: Icons.badge_outlined,
          title: 'Management',
          value: _buildManagementReviewValue(),
          isOk: true,
          onEdit: () => _jumpToStep(4),
        ),

        const SizedBox(height: 16),
        Center(
          child: Text(
            'By publishing you agree to our listing guidelines and confirm\nthis property is available for rent.',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: Colors.grey[700], fontSize: 11, height: 1.5),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
