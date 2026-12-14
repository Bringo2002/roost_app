import 'dart:io';

import 'package:flutter/services.dart';

/// Loads Roboto, the font Android draws the app's plain `TextStyle`s with.
///
/// `flutter test` has no real fonts: every character is drawn as a wide
/// square, so rows that fit on a real phone overflow in tests. The Flutter SDK
/// ships the Roboto files, so this reads them from there rather than adding
/// another copy of the font to the repository.
///
/// Call it from `setUpAll`, before any widget is pumped.
Future<void> loadRobotoFromSdk() async {
  final loader = FontLoader('Roboto');
  final files = _materialFontsDirectory()
      .listSync()
      .whereType<File>()
      .where((f) => RegExp(r'Roboto-[A-Za-z]+\.ttf$').hasMatch(f.path));
  for (final file in files) {
    final bytes = file.readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Directory _materialFontsDirectory() {
  final candidates = <String>[];

  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) candidates.add('$root/bin/cache/artifacts/material_fonts');

  // Otherwise walk up from the test runner, which lives inside the SDK's
  // bin/cache folder.
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    candidates.add('${dir.path}/artifacts/material_fonts');
    candidates.add('${dir.path}/cache/artifacts/material_fonts');
    dir = dir.parent;
  }

  for (final path in candidates) {
    final directory = Directory(path);
    if (directory.existsSync()) return directory;
  }
  throw StateError(
    'Could not find the Flutter SDK material_fonts folder. Looked in: ${candidates.join(', ')}',
  );
}
