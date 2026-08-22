import 'dart:typed_data';

/// Storage contract for equipment photos.
///
/// Mirrors the Catalog image storage contract so the detail/form screens can
/// stage, commit, discard, delete and read photos through one interface while
/// delegating the actual file I/O to the shared local storage engine.
abstract class EquipmentImageStorageService {
  Future<String> stageFromPick({
    required Uint8List bytes,
    required String extension,
  });

  Future<String> commitStaged({
    required String stagedReference,
    required String ownerId,
  });

  Future<void> discardStaged(String? stagedReference);

  Future<void> deleteCommitted(String? imageReference);

  Future<Uint8List?> readBytes(String imageReference);

  Future<bool> exists(String imageReference);
}
