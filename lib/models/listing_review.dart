/// Which part of the add-property wizard a review row summarizes.
enum ReviewSection {
  photos(0),
  basics(1),
  location(2),
  amenities(3),
  contact(4),
  management(4);

  const ReviewSection(this.editStep);

  /// Index of the wizard step the row's Edit link jumps back to.
  final int editStep;
}

/// One row of the add-property review step.
class ReviewItem {
  /// Creates a review row.
  const ReviewItem({
    required this.section,
    required this.title,
    required this.value,
    required this.isOk,
    this.badge,
  });

  /// The wizard section this row summarizes.
  final ReviewSection section;

  /// Row heading, e.g. `Photos`.
  final String title;

  /// What the landlord entered, or a placeholder such as `(not set)`.
  final String value;

  /// False when the section still needs attention before publishing.
  final bool isOk;

  /// Optional verified-style tag shown under the value, e.g. `GPS verified`.
  final String? badge;
}

/// What the add-property review step shows, computed from the form's values.
///
/// Plain Dart with no widgets, so the wording and the "needs attention"
/// rules can be tested without building a screen. Callers pass the values
/// already formatted for display where formatting is locale-driven
/// ([priceLabel]).
class ListingReview {
  const ListingReview._(this.items);

  /// Builds the six review rows, in wizard order.
  factory ListingReview({
    required int photoCount,
    required int minPhotos,
    required String title,
    required String houseTypeLabel,
    required double price,
    required String priceLabel,
    required int bedrooms,
    required int bathrooms,
    required String location,
    required bool locationConfirmed,
    required bool gpsVerified,
    required List<String> amenities,
    required String phone,
    required String managementSummary,
  }) {
    final trimmedLocation = location.trim();
    final trimmedPhone = phone.trim();

    return ListingReview._([
      ReviewItem(
        section: ReviewSection.photos,
        title: 'Photos',
        value: '$photoCount photo${photoCount == 1 ? '' : 's'} added',
        isOk: photoCount >= minPhotos,
      ),
      ReviewItem(
        section: ReviewSection.basics,
        title: 'Basics',
        value: '$houseTypeLabel · $priceLabel\n$bedrooms bed · $bathrooms bath',
        isOk: title.trim().isNotEmpty && price > 0,
      ),
      ReviewItem(
        section: ReviewSection.location,
        title: 'Location',
        value: trimmedLocation.isEmpty ? '(not set)' : trimmedLocation,
        isOk: locationConfirmed && trimmedLocation.isNotEmpty,
        badge: gpsVerified ? 'GPS verified' : null,
      ),
      ReviewItem(
        section: ReviewSection.amenities,
        title: 'Amenities',
        value: amenities.isEmpty ? 'None selected' : amenities.join(' · '),
        isOk: true,
      ),
      ReviewItem(
        section: ReviewSection.contact,
        title: 'Contact',
        value: trimmedPhone.isEmpty ? '(no phone)' : trimmedPhone,
        isOk: trimmedPhone.isNotEmpty,
      ),
      ReviewItem(
        section: ReviewSection.management,
        title: 'Management',
        value: managementSummary,
        isOk: true,
      ),
    ]);
  }

  /// The rows, in wizard order.
  final List<ReviewItem> items;

  /// One-line description of who manages the listing.
  ///
  /// A direct owner is just `Direct Owner`. A caretaker or agent is named,
  /// followed by any of: lives on-site (caretakers only), the owner awaiting
  /// endorsement, and the free-viewings pledge, joined with ` | `.
  static String managementSummary({
    required String managerRole,
    required String caretakerName,
    required bool caretakerLivesOnSite,
    required String ownerName,
    required bool noViewingFeePledge,
  }) {
    if (managerRole == 'LANDLORD') return 'Direct Owner';

    final role = managerRole == 'CARETAKER' ? 'Caretaker' : 'Agent';
    final parts = <String>['$role: ${caretakerName.trim()}'];
    if (managerRole == 'CARETAKER' && caretakerLivesOnSite) {
      parts.add('Lives on-site');
    }
    final owner = ownerName.trim();
    if (owner.isNotEmpty) {
      parts.add('Owner: $owner (pending endorsement)');
    }
    if (noViewingFeePledge) {
      parts.add('Free viewings pledged');
    }
    return parts.join(' | ');
  }
}
