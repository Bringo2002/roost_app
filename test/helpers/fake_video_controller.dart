import 'dart:ui' show Size;

import 'package:video_player/video_player.dart';

/// A [VideoPlayerController] that plays nothing and touches no platform
/// plugin, for widget tests, which have no video backend.
///
/// It mimics the parts of the real controller the video UI relies on:
/// [initialize] either fails or makes the value ready, [play] restarts a video
/// that has ended, and [finish] stands in for the video reaching its end.
class FakeVideoController extends VideoPlayerController {
  FakeVideoController({this.failToInitialize = false, this.videoDuration = const Duration(seconds: 10)})
    : super.networkUrl(Uri.parse('https://example.test/tour.mp4'));

  final bool failToInitialize;
  final Duration videoDuration;

  int initializeCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;

  @override
  Future<void> initialize() async {
    initializeCalls++;
    if (failToInitialize) throw Exception('The video could not be loaded');
    value = value.copyWith(isInitialized: true, duration: videoDuration, size: const Size(1280, 720));
  }

  @override
  Future<void> play() async {
    playCalls++;
    // Like the real controller: playing from the end starts over.
    final restart = value.isCompleted ? Duration.zero : value.position;
    value = value.copyWith(isPlaying: true, isCompleted: false, position: restart);
  }

  @override
  Future<void> pause() async {
    pauseCalls++;
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> seekTo(Duration position) async {
    value = value.copyWith(position: position, isCompleted: position == value.duration);
  }

  @override
  Future<void> setVolume(double volume) async {
    value = value.copyWith(volume: volume);
  }

  /// The video plays through to its last frame and stops there.
  void finish() {
    value = value.copyWith(isPlaying: false, position: videoDuration, isCompleted: true);
  }
}
