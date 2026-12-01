import 'package:roost_app/l10n/generated/app_localizations.dart';
import 'package:roost_app/utils/proof_tags.dart';

/// Localized text for a [ProofTag].
///
/// A tag's English [ProofTag.label] used to be what screens displayed, and
/// some screens also matched on it. The text is now chosen from the tag's
/// [ProofTag.kind] and [ProofTag.tone], which together decide it fully.
extension ProofTagLocalizedLabel on ProofTag {
  /// The pill text in the current language, e.g. "Photos rejected".
  ///
  /// A check that is done and one that was never attempted share their words
  /// for GPS, photos and documents ("GPS", "Photos", "Doc Proof"); the pill's
  /// colour and icon tell them apart.
  String localizedLabel(AppLocalizations l10n) {
    return switch (kind) {
      ProofKind.phone => switch (tone) {
          ProofTone.done => l10n.proofTagPhone,
          ProofTone.pending => l10n.proofTagPhonePending,
          ProofTone.problem || ProofTone.none => l10n.proofTagPhoneUnverified,
        },
      ProofKind.onSite => switch (tone) {
          ProofTone.done || ProofTone.none => l10n.proofTagGps,
          ProofTone.pending => l10n.proofTagGpsPending,
          ProofTone.problem => l10n.proofTagGpsFailed,
        },
      ProofKind.photos => switch (tone) {
          ProofTone.done || ProofTone.none => l10n.proofTagPhotos,
          ProofTone.pending => l10n.proofTagPhotosPending,
          ProofTone.problem => l10n.proofTagPhotosRejected,
        },
      ProofKind.documents => switch (tone) {
          ProofTone.done || ProofTone.none => l10n.proofTagDocProof,
          ProofTone.pending => l10n.proofTagDocPending,
          ProofTone.problem => l10n.proofTagDocRejected,
        },
    };
  }
}
