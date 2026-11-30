import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/services/rent_estimator_service.dart';

/// Localized, presentation-layer text for a [MarketRating].
///
/// The enum used to carry English `label` / `subtitle` getters, which put
/// UI wording in the service layer. They live here instead, taking the
/// already-resolved [AppLocalizations], the same way `property_labels.dart`
/// does for [Property].
extension MarketRatingLocalizedLabels on MarketRating {
  String label(AppLocalizations l10n) => switch (this) {
        MarketRating.greatDeal => l10n.marketRatingGreatDeal,
        MarketRating.fairPrice => l10n.marketRatingFairPrice,
        MarketRating.aboveMarket => l10n.marketRatingAboveAverage,
        MarketRating.unknown => l10n.marketRatingUnknown,
      };

  String subtitle(AppLocalizations l10n) => switch (this) {
        MarketRating.greatDeal => l10n.marketRatingGreatDealSubtitle,
        MarketRating.fairPrice => l10n.marketRatingFairPriceSubtitle,
        MarketRating.aboveMarket => l10n.marketRatingAboveAverageSubtitle,
        MarketRating.unknown => '',
      };
}
