import 'dart:typed_data';

/// Result of a local photo pick (bytes only — never exposes user path).
class PlayLocalPhotoPickResult {
  const PlayLocalPhotoPickResult({
    required this.bytes,
    required this.suggestedExtension,
  });

  final Uint8List bytes;

  /// Hint from picker; validation always uses magic bytes + MIME.
  final String suggestedExtension;
}

/// Production: file picker. Tests: fake. Never deletes/moves user originals.
abstract class PlayLocalPhotoPickerPort {
  /// Returns null when the user cancels.
  Future<PlayLocalPhotoPickResult?> pick();
}
