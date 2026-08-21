import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/core/media/services/app_image_memory_cache.dart';
import 'package:eventpro/core/media/services/local_app_image_storage_service.dart';

import 'team_image_storage_service.dart';

/// Local, offline-first storage for team member photos.
///
/// Reuses [LocalAppImageStorageService] with module-specific directory names
/// and reference prefixes so member photos never collide with Equipment,
/// Catalog or company-logo images. Bytes live on disk (application documents
/// directory); SQLite stores only the committed reference path.
class LocalTeamImageStorageService implements TeamImageStorageService {
  LocalTeamImageStorageService({
    required AppImageMemoryCache cache,
    Future<Directory> Function()? documentsDirectoryProvider,
  }) : _delegate = LocalAppImageStorageService(
          cache: cache,
          stagedReferencePrefix: stagedPrefix,
          committedReferencePrefix: committedPrefix,
          stagedDirectoryName: 'team_images_staged',
          committedDirectoryName: 'team_images',
          documentsDirectoryProvider: documentsDirectoryProvider,
        );

  static const stagedPrefix = 'team/images/staged/';
  static const committedPrefix = 'team/images/';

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
