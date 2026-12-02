import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/models/property.dart';

/// Localized, presentation-layer labels for a [Property].
///
/// These used to live on the model as `Property.bedroomDisplay`, which
/// baked English ("Studio", "Bedsitter", "bed"/"beds") into the data
/// layer. A model has no BuildContext and shouldn't know what language
/// the UI is in, so the formatting lives here instead, taking the
/// already-resolved [AppLocalizations].
extension PropertyLocalizedLabels on Property {
  /// "Studio" / "Bedsitter" for zero-bedroom listings (matching
  /// Zillow/Airbnb convention; unknown zero-bedroom types fall back to
  /// Studio), otherwise "1 bed" / "3 beds".
  String bedroomLabel(AppLocalizations l10n) {
    if (bedrooms <= 0) {
      return houseType.toUpperCase() == 'BEDSITTER'
          ? l10n.propertyTypeBedsitter
          : l10n.propertyTypeStudio;
    }
    return l10n.propertyBedroomCount(bedrooms);
  }

  /// The management-role badge shown on listing cards and the host card:
  /// "Direct Owner", "Caretaker Managed", "Landlord Endorsed Agent", ...
  String managementRoleLabel(AppLocalizations l10n) {
    if (isDirectLandlord) return l10n.propertyDetailRoleDirectOwner;
    if (isCaretaker) {
      return landlordEndorsed
          ? l10n.propertyDetailRoleEndorsedCaretaker
          : l10n.propertyDetailRoleCaretaker;
    }
    return landlordEndorsed
        ? l10n.propertyDetailRoleEndorsedAgent
        : l10n.propertyDetailRoleAgent;
  }

  /// The text the share button hands to the system share sheet. [price] is
  /// already formatted (currency and period); [link] is the listing URL.
  String shareText(AppLocalizations l10n, {required String price, required String link}) =>
      l10n.propertyDetailShareText(title, price, location, link);
}
