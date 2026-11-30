import 'package:flutter_test/flutter_test.dart';

import 'package:roost_app/l10n/generated/app_localizations_en.dart';
import 'package:roost_app/l10n/generated/app_localizations_sw.dart';

void main() {
  group('admin audit sheet strings', () {
    test('English placeholders fill in', () {
      final l10n = AppLocalizationsEn();
      expect(l10n.auditLandlordPhone('+254700000001'), 'Phone: +254700000001');
      expect(l10n.auditDocsTitle(2), 'ATTACHED OWNERSHIP PROOFS (2)');
      expect(l10n.auditPhotosTitle(4), 'LISTING PHOTOS (4)');
      expect(l10n.auditDocProofLabel(3), 'Doc Proof #3');
    });

    test('Swahili placeholders fill in', () {
      final l10n = AppLocalizationsSw();
      expect(l10n.auditLandlordPhone('+254700000001'), 'Simu: +254700000001');
      expect(l10n.auditDocsTitle(2), 'NYARAKA ZA UMILIKI ZILIZOAMBATISHWA (2)');
      expect(l10n.auditPhotosTitle(4), 'PICHA ZA TANGAZO (4)');
      expect(l10n.auditDocProofLabel(3), 'Uthibitisho wa Hati #3');
    });

    test('every fixed string has its own Swahili text, not the English',
        () {
      final en = AppLocalizationsEn();
      final sw = AppLocalizationsSw();
      final pairs = <String, List<String>>{
        'auditLandlordFallbackName': [
          en.auditLandlordFallbackName,
          sw.auditLandlordFallbackName,
        ],
        'auditLandlordNoPhone': [
          en.auditLandlordNoPhone,
          sw.auditLandlordNoPhone,
        ],
        'auditScreeningTitle': [
          en.auditScreeningTitle,
          sw.auditScreeningTitle,
        ],
        'auditScreeningNotRecorded': [
          en.auditScreeningNotRecorded,
          sw.auditScreeningNotRecorded,
        ],
        'auditScreeningExplanation': [
          en.auditScreeningExplanation,
          sw.auditScreeningExplanation,
        ],
        'auditDocsEmpty': [
          en.auditDocsEmpty,
          sw.auditDocsEmpty,
        ],
        'auditPhotosEmpty': [
          en.auditPhotosEmpty,
          sw.auditPhotosEmpty,
        ],
      };
      for (final entry in pairs.entries) {
        expect(
          entry.value[1],
          isNot(entry.value[0]),
          reason: '${entry.key} is untranslated',
        );
      }
    });

    test('English approval message reads as before', () {
      expect(
        AppLocalizationsEn().auditApproveMessage(
          'Riverside Studio',
          'Owner phone: verified\nOn-site GPS: passed',
        ),
        'Approve the photos for "Riverside Studio"?\n\n'
        'Owner phone: verified\nOn-site GPS: passed\n\n'
        'The Verified badge is awarded once the owner phone, on-site and '
        'photo checks have all passed.',
      );
    });

    test('Swahili approval message keeps the title and the facts', () {
      final message = AppLocalizationsSw().auditApproveMessage(
        'Riverside Studio',
        'Simu ya mmiliki: imethibitishwa',
      );
      expect(message, contains('"Riverside Studio"'));
      expect(message, contains('Simu ya mmiliki: imethibitishwa'));
    });

    test('check lines put the state after the label in both languages', () {
      expect(
        AppLocalizationsEn().auditApproveFactPhone('not verified'),
        'Owner phone: not verified',
      );
      expect(
        AppLocalizationsEn().auditApproveFactOnSite('passed'),
        'On-site GPS: passed',
      );
      expect(
        AppLocalizationsSw().auditApproveFactPhone('haijathibitishwa'),
        'Simu ya mmiliki: haijathibitishwa',
      );
    });

    test('every button, dialog and state string has its own Swahili text',
        () {
      final en = AppLocalizationsEn();
      final sw = AppLocalizationsSw();
      final pairs = <String, List<String>>{
        'auditRejectPhotos': [
          en.auditRejectPhotos,
          sw.auditRejectPhotos,
        ],
        'auditApprovePhotos': [
          en.auditApprovePhotos,
          sw.auditApprovePhotos,
        ],
        'auditProcessing': [
          en.auditProcessing,
          sw.auditProcessing,
        ],
        'auditCancel': [
          en.auditCancel,
          sw.auditCancel,
        ],
        'auditConfirm': [
          en.auditConfirm,
          sw.auditConfirm,
        ],
        'auditConfirmReject': [
          en.auditConfirmReject,
          sw.auditConfirmReject,
        ],
        'auditRejectPrompt': [
          en.auditRejectPrompt,
          sw.auditRejectPrompt,
        ],
        'auditRejectHint': [
          en.auditRejectHint,
          sw.auditRejectHint,
        ],
        'auditPhoneVerified': [
          en.auditPhoneVerified,
          sw.auditPhoneVerified,
        ],
        'auditPhonePending': [
          en.auditPhonePending,
          sw.auditPhonePending,
        ],
        'auditPhoneUnverified': [
          en.auditPhoneUnverified,
          sw.auditPhoneUnverified,
        ],
        'auditOnSitePassed': [
          en.auditOnSitePassed,
          sw.auditOnSitePassed,
        ],
        'auditOnSitePending': [
          en.auditOnSitePending,
          sw.auditOnSitePending,
        ],
        'auditOnSiteFailed': [
          en.auditOnSiteFailed,
          sw.auditOnSiteFailed,
        ],
        'auditOnSiteNotChecked': [
          en.auditOnSiteNotChecked,
          sw.auditOnSiteNotChecked,
        ],
        'auditDocsCaptionAccepted': [
          en.auditDocsCaptionAccepted,
          sw.auditDocsCaptionAccepted,
        ],
        'auditDocsCaptionRejected': [
          en.auditDocsCaptionRejected,
          sw.auditDocsCaptionRejected,
        ],
        'auditDocsCaptionUnderReview': [
          en.auditDocsCaptionUnderReview,
          sw.auditDocsCaptionUnderReview,
        ],
        'auditDocsCaptionUploaded': [
          en.auditDocsCaptionUploaded,
          sw.auditDocsCaptionUploaded,
        ],
        'auditDocsCaptionNote': [
          en.auditDocsCaptionNote,
          sw.auditDocsCaptionNote,
        ],
      };
      for (final entry in pairs.entries) {
        expect(
          entry.value[1],
          isNot(entry.value[0]),
          reason: '${entry.key} is untranslated',
        );
      }
    });

    test('phone check states are all different from each other', () {
      for (final l10n in [AppLocalizationsEn(), AppLocalizationsSw()]) {
        final texts = [
          l10n.auditPhoneVerified,
          l10n.auditPhonePending,
          l10n.auditPhoneUnverified,
        ];
        expect(texts.toSet(), hasLength(texts.length));
      }
    });

    test('on-site check states are all different from each other', () {
      for (final l10n in [AppLocalizationsEn(), AppLocalizationsSw()]) {
        final texts = [
          l10n.auditOnSitePassed,
          l10n.auditOnSitePending,
          l10n.auditOnSiteFailed,
          l10n.auditOnSiteNotChecked,
        ];
        expect(texts.toSet(), hasLength(texts.length));
      }
    });

    test('documents captions are all different from each other', () {
      for (final l10n in [AppLocalizationsEn(), AppLocalizationsSw()]) {
        final texts = [
          l10n.auditDocsCaptionAccepted,
          l10n.auditDocsCaptionRejected,
          l10n.auditDocsCaptionUnderReview,
          l10n.auditDocsCaptionUploaded,
          l10n.auditDocsCaptionNote,
        ];
        expect(texts.toSet(), hasLength(texts.length));
      }
    });
  });
}
