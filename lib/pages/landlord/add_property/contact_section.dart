// ignore_for_file: invalid_use_of_protected_member
//
// Contact and description step.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _ContactSection on _AddPropertyPageState {
  // ─────────────────────────────────────────────────────────────────────
  // STEP 4 — Contact + Description
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildContactStep() {
    const maxDesc = 500;
    final descLen = _descriptionCtrl.text.length;
    final showCaretakerFields = _managerRole != 'LANDLORD';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          stepNumber: 5,
          title: 'Contact & Management',
          subtitle: 'Who manages this property and how renters can reach them',
        ),
        const SizedBox(height: 24),

        // ── Management Role Selector ──
        Text(
          'Who are you?',
          style: TextStyle(
            color: Colors.grey[300],
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _RoleChip(
              label: 'Direct Owner',
              icon: Icons.home_outlined,
              selected: _managerRole == 'LANDLORD',
              onTap: () => setState(() {
                _managerRole = 'LANDLORD';
              }),
            ),
            const SizedBox(width: 8),
            _RoleChip(
              label: 'Caretaker',
              icon: Icons.person_pin_outlined,
              selected: _managerRole == 'CARETAKER',
              onTap: () => setState(() {
                _managerRole = 'CARETAKER';
                _amenityState['caretaker'] = true;
              }),
            ),
            const SizedBox(width: 8),
            _RoleChip(
              label: 'Agent',
              icon: Icons.support_agent_outlined,
              selected: _managerRole == 'AGENT',
              onTap: () => setState(() {
                _managerRole = 'AGENT';
              }),
            ),
          ],
        ),
        const SizedBox(height: 20),

        // ── Your phone (always shown — the listing owner's phone) ──
        Text(
          'Your phone number',
          style: TextStyle(color: Colors.grey[400], fontSize: 12),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                '${CountryService.config.flag}  ${CountryService.config.dialCode}',
                style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('Phone number',
                    errorText: _errors['phone']),
                onChanged: (_) => _clearError('phone'),
              ),
            ),
          ],
        ),

        // ── Caretaker / Agent fields (shown when role != LANDLORD) ──
        if (showCaretakerFields) ...[
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardIndigoDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderIndigoDark),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _managerRole == 'CARETAKER'
                          ? Icons.person_pin_outlined
                          : Icons.support_agent_outlined,
                      color: AppColors.indigo,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _managerRole == 'CARETAKER'
                          ? 'On-site Caretaker Details'
                          : 'Agent Details',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Tenants will see this contact for property viewings',
                  style: TextStyle(color: Colors.grey[500], fontSize: 11),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _caretakerNameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration(
                    _managerRole == 'CARETAKER'
                        ? 'Caretaker full name'
                        : 'Agent full name',
                    errorText: _errors['caretakerName'],
                  ),
                  onChanged: (_) => _clearError('caretakerName'),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        CountryService.config.dialCode,
                        style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _caretakerPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration(
                          _managerRole == 'CARETAKER'
                              ? 'Caretaker phone'
                              : 'Agent phone',
                          errorText: _errors['caretakerPhone'],
                        ),
                        onChanged: (_) => _clearError('caretakerPhone'),
                      ),
                    ),
                  ],
                ),
                if (_managerRole == 'CARETAKER') ...[
                  const SizedBox(height: 14),
                  _ToggleRow(
                    label: 'Lives on the property',
                    value: _caretakerLivesOnSite,
                    onChanged: (v) => setState(() => _caretakerLivesOnSite = v),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Optional: Owner/Landlord verification (for caretaker/agent) ──
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.cardNavy,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: AppColors.borderNavy.withValues(alpha: 0.6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_outlined,
                        color: AppColors.landlordAccent, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Landlord Endorsement (optional)',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Add the property owner\'s details so they can endorse '
                  'your listing via WhatsApp. This earns a trust badge '
                  'but is not required to publish.',
                  style: TextStyle(
                      color: Colors.grey[500], fontSize: 11, height: 1.4),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _ownerNameCtrl,
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration('Owner / Landlord name'),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        CountryService.config.dialCode,
                        style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _ownerPhoneCtrl,
                        keyboardType: TextInputType.phone,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration('Owner / Landlord phone'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 20),

        // ── No Viewing Fee Pledge ──
        GestureDetector(
          onTap: () =>
              setState(() => _noViewingFeePledge = !_noViewingFeePledge),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _noViewingFeePledge
                  ? AppColors.landlordAccent.withValues(alpha: 0.1)
                  : AppColors.surfaceContainer,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _noViewingFeePledge
                    ? AppColors.landlordAccent
                    : AppColors.borderDeep,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _noViewingFeePledge
                      ? Icons.check_circle
                      : Icons.check_circle_outline,
                  color: _noViewingFeePledge
                      ? AppColors.landlordAccent
                      : Colors.grey[600],
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '100% Free Viewings Guarantee',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'I pledge never to charge tenants for property viewings',
                        style: TextStyle(color: Colors.grey[500], fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // ── Description ──
        Stack(
          children: [
            TextField(
              controller: _descriptionCtrl,
              maxLines: 5,
              maxLength: maxDesc,
              style: const TextStyle(color: Colors.white),
              decoration: _inputDecoration('Describe the property (optional)',
                  counterText: ''),
              onChanged: (_) => setState(() {}),
            ),
            Positioned(
              bottom: 10,
              right: 12,
              child: Text(
                '$descLen / $maxDesc',
                style: TextStyle(
                    color: descLen > maxDesc * 0.9
                        ? AppColors.warning
                        : Colors.grey[600],
                    fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}
