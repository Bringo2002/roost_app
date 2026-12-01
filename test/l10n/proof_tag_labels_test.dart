import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations_en.dart';
import 'package:roost_app/l10n/generated/app_localizations_sw.dart';
import 'package:roost_app/l10n/proof_tag_labels.dart';
import 'package:roost_app/models/property.dart';
import 'package:roost_app/models/property_verification.dart';
import 'package:roost_app/utils/proof_tags.dart';

Property _property({
  PropertyVerification? verification,
  bool gpsVerified = false,
  bool documentVerified = false,
}) =>
    Property.fromJson({
      'title': 'Sunny 1BR',
      'description': 'Bright',
      'location': 'Kilimani, Nairobi',
      'price': 25000.0,
      'bedrooms': 1,
      'type': 'RENTAL',
      'landlordPhone': '+254712345678',
      'available': true,
      'gpsVerified': gpsVerified,
      'documentVerified': documentVerified,
    }).copyWith(verification: verification);

PropertyVerification _verification({
  PhoneState phone = PhoneState.unverified,
  OnSiteState onSite = OnSiteState.notAttempted,
  PhotosState photos = PhotosState.notSubmitted,
  DocumentsState documents = DocumentsState.notSubmitted,
}) =>
    PropertyVerification(
      phone: phone,
      location: LocationState.confirmed,
      onSite: onSite,
      photos: photos,
      documents: documents,
      authority: AuthorityState.notEstablished,
      badgeEarned: false,
    );

/// Every tag [proofTagsFor] can produce: each state of each check, plus the
/// two fallback tags used when the backend sent no verification record.
List<ProofTag> _everyTag() => [
      for (final s in PhoneState.values)
        ...proofTagsFor(_property(verification: _verification(phone: s))),
      for (final s in OnSiteState.values)
        ...proofTagsFor(_property(verification: _verification(onSite: s))),
      for (final s in PhotosState.values)
        ...proofTagsFor(_property(verification: _verification(photos: s))),
      for (final s in DocumentsState.values)
        ...proofTagsFor(_property(verification: _verification(documents: s))),
      ...proofTagsFor(_property()),
      ...proofTagsFor(_property(gpsVerified: true, documentVerified: true)),
    ];

void main() {
  group('ProofTag.localizedLabel', () {
    test('in English it reads exactly as the tag label always did', () {
      final l10n = AppLocalizationsEn();
      for (final tag in _everyTag()) {
        expect(tag.localizedLabel(l10n), tag.label,
            reason: '${tag.kind} / ${tag.tone}');
      }
    });

    test('in Swahili every pill has text of its own', () {
      final en = AppLocalizationsEn();
      final sw = AppLocalizationsSw();
      for (final tag in _everyTag()) {
        final text = tag.localizedLabel(sw);
        expect(text, isNotEmpty);
        // "GPS" is the same word in both languages.
        if (tag.localizedLabel(en) != 'GPS') {
          expect(text, isNot(tag.localizedLabel(en)),
              reason: '${tag.kind} / ${tag.tone} is untranslated');
        }
      }
    });

    test('a state that is pending or failed never reads like a finished one',
        () {
      final sw = AppLocalizationsSw();
      final done = ProofTag('x', ProofTone.done, kind: ProofKind.photos);
      final pending = ProofTag('x', ProofTone.pending, kind: ProofKind.photos);
      final problem = ProofTag('x', ProofTone.problem, kind: ProofKind.photos);

      expect({
        done.localizedLabel(sw),
        pending.localizedLabel(sw),
        problem.localizedLabel(sw),
      }, hasLength(3));
    });
  });
}
