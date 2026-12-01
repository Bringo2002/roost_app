import 'package:roost_app/models/property.dart';
import 'package:roost_app/models/property_verification.dart';

/// How a proof tag should look.
enum ProofTone {
  /// Checked and accepted.
  done,

  /// Submitted and waiting on someone.
  pending,

  /// Rejected or failed; the lister has something to fix.
  problem,

  /// Nothing yet.
  none,
}

/// Which check a [ProofTag] reports on.
enum ProofKind {
  /// The owner's phone number.
  phone,

  /// The on-site GPS check.
  onSite,

  /// The listing photos.
  photos,

  /// The ownership documents.
  documents,
}

/// One small status pill in the verification hub, e.g. "Photos rejected".
class ProofTag {
  /// Creates a tag.
  const ProofTag(this.label, this.tone, {required this.kind});

  /// The pill's English text. Code that needs to know which check a tag is
  /// should read [kind], not match on this.
  final String label;

  /// How the pill is coloured.
  final ProofTone tone;

  /// Which check this pill reports on.
  final ProofKind kind;
}

/// The hub's pills for [property], from what the backend says has been
/// checked. "Uploaded" and "approved" are different things and look different:
/// a lister whose photos were rejected needs to see that, not a pill that is
/// merely unticked.
///
/// A property without a [Property.verification] (the backend didn't send one)
/// falls back to the two flags it does send. It is not assumed that the phone
/// is verified.
List<ProofTag> proofTagsFor(Property property) {
  final v = property.verification;
  if (v == null) {
    return [
      ProofTag(
        'GPS',
        property.gpsVerified ? ProofTone.done : ProofTone.none,
        kind: ProofKind.onSite,
      ),
      ProofTag(
        'Doc Proof',
        property.documentVerified ? ProofTone.done : ProofTone.none,
        kind: ProofKind.documents,
      ),
    ];
  }
  return [
    _phone(v.phone),
    _onSite(v.onSite),
    _photos(v.photos),
    _documents(v.documents),
  ];
}

ProofTag _phone(PhoneState state) {
  const kind = ProofKind.phone;
  return switch (state) {
    PhoneState.verified => const ProofTag('Phone', ProofTone.done, kind: kind),
    PhoneState.pending =>
      const ProofTag('Phone pending', ProofTone.pending, kind: kind),
    PhoneState.unverified =>
      const ProofTag('Phone unverified', ProofTone.none, kind: kind),
  };
}

ProofTag _onSite(OnSiteState state) {
  const kind = ProofKind.onSite;
  return switch (state) {
    OnSiteState.passed => const ProofTag('GPS', ProofTone.done, kind: kind),
    OnSiteState.pending =>
      const ProofTag('GPS pending', ProofTone.pending, kind: kind),
    OnSiteState.failed =>
      const ProofTag('GPS failed', ProofTone.problem, kind: kind),
    OnSiteState.notAttempted =>
      const ProofTag('GPS', ProofTone.none, kind: kind),
  };
}

ProofTag _photos(PhotosState state) {
  const kind = ProofKind.photos;
  return switch (state) {
    PhotosState.approved =>
      const ProofTag('Photos', ProofTone.done, kind: kind),
    PhotosState.submitted ||
    PhotosState.underReview =>
      const ProofTag('Photos pending', ProofTone.pending, kind: kind),
    PhotosState.rejected =>
      const ProofTag('Photos rejected', ProofTone.problem, kind: kind),
    PhotosState.notSubmitted =>
      const ProofTag('Photos', ProofTone.none, kind: kind),
  };
}

ProofTag _documents(DocumentsState state) {
  const kind = ProofKind.documents;
  return switch (state) {
    DocumentsState.accepted =>
      const ProofTag('Doc Proof', ProofTone.done, kind: kind),
    DocumentsState.uploaded ||
    DocumentsState.underReview =>
      const ProofTag('Doc pending', ProofTone.pending, kind: kind),
    DocumentsState.rejected =>
      const ProofTag('Doc rejected', ProofTone.problem, kind: kind),
    DocumentsState.notSubmitted =>
      const ProofTag('Doc Proof', ProofTone.none, kind: kind),
  };
}
