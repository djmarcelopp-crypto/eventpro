import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/core/media/services/app_image_memory_cache.dart';
import 'package:eventpro/core/media/services/local_app_image_storage_service.dart';

import 'equipment_image_storage_service.dart';

/// Local, offline-first storage for equipment photos.
///
/// Reuses [LocalAppImageStorageService] with module-specific directory names
/// and reference prefixes so equipment photos never collide with Catalog or
/// company-logo images. Bytes live on disk (application documents directory);
/// SQLite stores only the committed reference path.
class LocalEquipmentImageStorageService
    implements EquipmentImageStorageService {
  LocalEquipmentImageStorageService({
    required AppImageMemoryCache cache,
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _delegate = LocalAppImageStorageService(
          cache: cache,
          stagedReferencePrefix: stagedPrefix,
          committedReferencePrefix: committedPrefix,
          stagedDirectoryName: 'equipment_images_staged',
          committedDirectoryName: 'equipment_images',
          documentsDirectoryProvider: documentsDirectoryProvider,
        );

  static const stagedPrefix = 'equipment/images/staged/';
  static const committedPrefix = 'equipment/images/';

  final LocalAppImageStorageService _delegate;

  @override
  Future<String> stageFromPick({
    required Uint8List bytes,
    required String extension,
  }) {
    return _delegate.stageFromPick(bytes: bytes, extension: extension);
  }

  @override
  Future<String> commitStaged({
    required String stagedReference,
    required String ownerId,
  }) {
    return _delegate.commitStaged(
      stagedReference: stagedReference,
      ownerId: ownerId,
    );
  }

  @override
  Future<void> discardStaged(String? stagedReference) {
    return _delegate.discardStaged(stagedReference);
  }

  @override
  Future<void> deleteCommitted(String? imageReference) {
    return _delegate.deleteCommitted(imageReference);
  }

  @override
  Future<Uint8List?> readBytes(String imageReference) {
    return _delegate.readBytes(imageReference);
  }

  @override
  Future<bool> exists(String imageReference) {
    return _delegate.exists(imageReference);
  }
}
