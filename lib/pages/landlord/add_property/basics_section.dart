// ignore_for_file: invalid_use_of_protected_member
//
// Basics step and the AI rent suggestion shown on it.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _BasicsSection on _AddPropertyPageState {
  Future<void> _fetchAiEstimate() async {
    final location = _locationCtrl.text.trim();
    if (location.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a location first to get AI rent estimates.')),
      );
      return;
    }
    setState(() => _loadingAiEstimate = true);
    try {
      final draft = Property(
        id: 0,
        title: _titleCtrl.text.isEmpty ? 'Listing' : _titleCtrl.text,
        description: _descriptionCtrl.text,
        location: location,
        price: double.tryParse(_priceCtrl.text.trim()) ?? 0,
        bedrooms: _bedrooms,
        type: _houseType,
        houseType: _houseType,
        landlordPhone: _phoneCtrl.text.isEmpty ? '+254700000000' : _phoneCtrl.text,
        available: true,
        bathrooms: _bathrooms,
        imageUrls: const [],
        parking: _amenityState['parking'] ?? false,
        furnished: _amenityState['furnished'] ?? false,
        wifi: _amenityState['wifi'] ?? false,
        generator: _amenityState['generator'] ?? false,
        pool: _amenityState['pool'] ?? false,
        gym: _amenityState['gym'] ?? false,
        elevator: _amenityState['elevator'] ?? false,
        balcony: _amenityState['balcony'] ?? false,
        security: _amenityState['security'] ?? false,
        solar: _amenityState['solar'] ?? false,
      );
      final est = await RentEstimatorService.estimate(draft);
      if (mounted) {
        setState(() {
          _aiRentEstimate = est;
          _loadingAiEstimate = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingAiEstimate = false);
    }
  }

  Widget _buildAiRentRecommendationBanner() {
    final est = _aiRentEstimate;
    final currency = CountryService.config.currencySymbol;

    return Container(
      margin: const EdgeInsets.only(top: 14, bottom: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.infoNavy,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.skyBlue.withAlpha(100)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('✨', style: TextStyle(fontSize: 16)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'AI Market Pricing Advisor',
                  style: TextStyle(color: AppColors.skyBlue, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              if (_loadingAiEstimate)
                const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.skyBlue))
              else
                InkWell(
                  onTap: _fetchAiEstimate,
                  child: const Text('Calculate', style: TextStyle(color: Colors.white70, fontSize: 12, decoration: TextDecoration.underline)),
                ),
            ],
          ),
          if (est != null) ...[
            const SizedBox(height: 8),
            Text(
              'Fair Market Range: $currency ${NumberFormat('#,###').format(est.minPrice)} – $currency ${NumberFormat('#,###').format(est.maxPrice)} / mo',
              style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Based on ${est.comparableCount} comparable listings in ${_locationCtrl.text.trim().isNotEmpty ? _locationCtrl.text.trim() : 'this area'}.',
              style: TextStyle(color: Colors.grey[400], fontSize: 11),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.skyBlue,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                setState(() {
                  _priceCtrl.text = est.medianPrice.round().toString();
                });
              },
              icon: const Icon(Icons.auto_fix_high, size: 14),
              label: Text('Apply Recommended Rent ($currency ${NumberFormat('#,###').format(est.medianPrice)})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          ] else if (!_loadingAiEstimate) ...[
            const SizedBox(height: 6),
            Text(
              'Enter location above and tap Calculate for live market rate insights.',
              style: TextStyle(color: Colors.grey[400], fontSize: 11),
            ),
          ],
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────
  // STEP 1 — Basics
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildBasicsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          stepNumber: 2,
          title: 'Basic Information',
          subtitle: 'Title, type, rent, and rooms',
        ),
        const SizedBox(height: 24),

        TextField(
          controller: _titleCtrl,
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration(
              'Listing title (e.g. Modern 2BR Apartment)',
              errorText: _errors['title']),
          onChanged: (_) => _clearError('title'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _buildingNameCtrl,
          style: const TextStyle(color: Colors.white),
          decoration: _inputDecoration('Building / apartment name (optional)'),
        ),
        const SizedBox(height: 20),

        // House type chip selector
        Text('House Type',
            style: TextStyle(
                color: Colors.grey[500],
                fontSize: 12,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: _houseTypes.map((type) {
              final selected = _houseType == type;
              return GestureDetector(
                onTap: () => setState(() => _houseType = type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : AppColors.surfaceContainer,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color:
                            selected ? Colors.white : AppColors.surfaceContainerHighest),
                  ),
                  child: Text(
                    _houseTypeLabels[type] ?? type,
                    style: TextStyle(
                      color: selected ? Colors.black : Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),

        const SizedBox(height: 20),

        // Price + deposit
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration(
                    'Monthly rent (${CountryService.config.currencyCode})',
                    errorText: _errors['price'],
                    prefixIcon: const Icon(Icons.attach_money,
                        color: Colors.white38, size: 18)),
                onChanged: (_) => _clearError('price'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _depositCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Deposit terms (optional)'),
              ),
            ),
          ],
        ),

        _buildAiRentRecommendationBanner(),

        const SizedBox(height: 20),

        // Utility Breakdown Section
        Text(
          'Utility Breakdown & Additional Fees',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _waterFeeCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Water fee/mo'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _garbageFeeCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Garbage fee/mo'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _serviceChargeCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Service charge'),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Text(
          'Electricity Billing',
          style: TextStyle(color: Colors.grey[500], fontSize: 12, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildElectricityChip('tokens', 'Prepaid Tokens'),
              const SizedBox(width: 8),
              _buildElectricityChip('postpaid', 'Postpaid Bill'),
              const SizedBox(width: 8),
              _buildElectricityChip('included', 'Included in Rent'),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Beds / Baths steppers
        Text('Rooms',
            style: TextStyle(
                color: Colors.grey[500],
                fontSize: 12,
                fontWeight: FontWeight.w500)),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StepperField(
                label: 'Bedrooms',
                value: _bedrooms,
                min: 0,
                onChanged: (v) => setState(() => _bedrooms = v),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StepperField(
                label: 'Bathrooms',
                value: _bathrooms,
                min: 0,
                onChanged: (v) => setState(() => _bathrooms = v),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildElectricityChip(String type, String label) {
    final isSelected = _electricityType == type;
    return GestureDetector(
      onTap: () => setState(() => _electricityType = type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : AppColors.surfaceContainer,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? Colors.white : AppColors.surfaceContainerHighest,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
