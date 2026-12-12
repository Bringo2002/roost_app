/// Labels for the property video controls.
///
/// Plain English for now: localisation is on hold until the app launches
/// beyond English-speaking markets. When it resumes, these move into the ARB
/// files next to `heroGalleryMuteVideo` / `heroGalleryUnmuteVideo`, which the
/// video controls already use.
abstract final class VideoLabels {
  static const String tour = 'Video tour';
  static const String tourHint = 'Jumps to the video of this property';
  static const String play = 'Play video';
  static const String pause = 'Pause video';
  static const String replay = 'Replay video';
  static const String fullScreen = 'Full screen';
  static const String progress = 'Video progress';
  static const String badge = 'Video';
  static const String badgeSemantics = 'Has a video tour';
}
