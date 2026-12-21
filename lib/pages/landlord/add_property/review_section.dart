// ignore_for_file: invalid_use_of_protected_member
//
// Review step, and the values it summarises.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _ReviewSection on _AddPropertyPageState {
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
    final price = double.tryParse(_priceCtrl.text.trim()) ?? 0;
    final selectedStandard = kAmenityOptions
        .where((a) => _amenityState[a.key] == true)
        .map((a) => a.label);

    final review = ListingReview(
      photoCount: _imageUrls.length,
      minPhotos: _minPhotos,
      title: _titleCtrl.text,
      houseTypeLabel: _houseTypeLabels[_houseType] ?? _houseType,
      price: price,
      priceLabel: CountryService.pricePerMonth(price),
      bedrooms: _bedrooms,
      bathrooms: _bathrooms,
      location: _locationCtrl.text,
      locationConfirmed: _locationConfirmed,
      gpsVerified: _gpsVerified,
      amenities: [...selectedStandard, ..._customAmenities],
      phone: _phoneCtrl.text,
      managementSummary: ListingReview.managementSummary(
        managerRole: _managerRole,
        caretakerName: _caretakerNameCtrl.text,
        caretakerLivesOnSite: _caretakerLivesOnSite,
        ownerName: _ownerNameCtrl.text,
        noViewingFeePledge: _noViewingFeePledge,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          stepNumber: 6,
          title: 'Review Your Listing',
          subtitle: 'Everything looks right? Hit publish!',
        ),
        const SizedBox(height: 16),
        ReviewStep(
          review: review,
          preview: PropertyCard(
            property: _buildPreviewProperty(),
            margin: EdgeInsets.zero,
          ),
          onEdit: _jumpToStep,
        ),
      ],
    );
  }
}
