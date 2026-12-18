// ignore_for_file: invalid_use_of_protected_member
//
// Amenities step.
// Part of the add-property wizard (see add_property_page.dart). These are
// members of the wizard's State, split out by step so each file stays
// readable; they share its fields and setState.

part of '../add_property_page.dart';

extension _AmenitiesSection on _AddPropertyPageState {
  // ─────────────────────────────────────────────────────────────────────
  // STEP 3 — Amenities
  // ─────────────────────────────────────────────────────────────────────

  Widget _buildAmenitiesStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StepHeader(
          stepNumber: 4,
          title: 'Amenities & Features',
          subtitle: 'Select all features available at your property',
        ),
        const SizedBox(height: 24),
        AmenitiesStep(
          selected: _amenityState,
          customAmenities: _customAmenities,
          onToggle: (key, value) => setState(() => _amenityState[key] = value),
          onAddCustom: (name) => setState(() => _customAmenities.add(name)),
          onRemoveCustom: (name) =>
              setState(() => _customAmenities.remove(name)),
        ),
      ],
    );
  }
}
