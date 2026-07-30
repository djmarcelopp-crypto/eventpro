import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/play_local_photo/play_local_photo.dart';

/// Temporary filesystem store under system temp (never Documents / SQLite).
class TempPlayLocalPhotoStore implements PlayLocalPhotoStorePort {
  TempPlayLocalPhotoStore({
    this._rootOverride,
    Future<Directory> Function()? temporaryDirectoryProvider,
    PlayLocalPhotoIdGenerator? idGenerator,
  }) : _temporaryDirectoryProvider =
           temporaryDirectoryProvider ?? getTemporaryDirectory,
       _idGenerator = idGenerator ?? SecurePlayLocalPhotoIdGenerator();

  final Directory? _rootOverride;
  final Future<Directory> Function() _temporaryDirectoryProvider;
  final PlayLocalPhotoIdGenerator _idGenerator;

  Future<Directory> _root() async {
    final override = _rootOverride;
    if (override != null) {
      await _rejectIfLink(override.path);
      await override.create(recursive: true);
      return _canonicalizeExistingDirectory(override);
    }
    final tmp = await _temporaryDirectoryProvider();
    final root = Directory(
      p.join(tmp.path, PlayLocalPhotoLimits.rootDirectoryName),
    );
    await _rejectIfLink(root.path);
    await root.create(recursive: true);
    return _canonicalizeExistingDirectory(root);
  }

  Future<Directory> _canonicalizeExistingDirectory(Directory dir) async {
    await _rejectIfLink(dir.path);
    if (!await dir.exists()) {
      return Directory(p.normalize(dir.absolute.path));
    }
    final resolved = p.normalize(await dir.resolveSymbolicLinks());
    await _rejectIfLink(resolved);
    return Directory(resolved);
  }

  Directory _sessionDir(Directory root, String sessionId) {
    final key = playLocalPhotoSessionStorageKey(sessionId);
    assertPlayLocalPhotoStorageKey(key);
    return Directory(p.join(root.path, key));
  }

  Directory _attachmentDir(Directory sessionDir, String attachmentId) {
    final key = playLocalPhotoAttachmentStorageKey(attachmentId);
    assertPlayLocalPhotoStorageKey(key);
    return Directory(p.join(sessionDir.path, key));
  }

  Future<void> _assertLexicalWithin(
    Directory root,
    FileSystemEntity entity,
  ) async {
    final normalizedRoot = p.normalize(root.absolute.path);
    final absoluteEntity = p.normalize(entity.absolute.path);
    if (absoluteEntity != normalizedRoot &&
        !p.isWithin(normalizedRoot, absoluteEntity)) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
  }

  Future<void> _assertWithin(Directory root, FileSystemEntity entity) async {
    await _assertLexicalWithin(root, entity);
    if (await FileSystemEntity.isLink(entity.path)) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
    if (await entity.exists()) {
      final normalizedRoot = p.normalize(root.absolute.path);
      final resolved = p.normalize(await entity.resolveSymbolicLinks());
      if (resolved != normalizedRoot && !p.isWithin(normalizedRoot, resolved)) {
        throw const PlayLocalPhotoStoreException(
          PlayLocalPhotoLimits.genericAttachFailurePt,
        );
      }
    }
  }

  Future<void> _rejectIfLink(String path) async {
    if (await FileSystemEntity.isLink(path)) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
  }

  String _originalName(String mimeType) =>
      '${PlayLocalPhotoLimits.originalBaseName}.'
      '${playLocalPhotoExtensionForMime(mimeType)}';

  @override
  Future<String> createSession({required String sessionId}) async {
    final root = await _root();
    var candidate = sessionId;
    for (
      var attempt = 0;
      attempt < PlayLocalPhotoLimits.maxIdCollisionRetries;
      attempt++
    ) {
      if (attempt > 0) {
        candidate = _idGenerator.nextSessionId();
      }
      final dir = _sessionDir(root, candidate);
      await _assertWithin(root, dir);
      if (await FileSystemEntity.isLink(dir.path)) {
        throw const PlayLocalPhotoStoreException(
          PlayLocalPhotoLimits.genericAttachFailurePt,
        );
      }
      if (await dir.exists()) {
        continue;
      }
      await dir.create(recursive: true);
      await _rejectIfLink(dir.path);
      return candidate;
    }
    throw const PlayLocalPhotoIdCollisionException();
  }

  @override
  Future<void> stageAttachment({
    required String sessionId,
    required String attachmentId,
    required String mimeType,
    required Uint8List originalBytes,
    required Uint8List thumbnailPngBytes,
  }) async {
    final root = await _root();
    final sessionDir = _sessionDir(root, sessionId);
    await _assertWithin(root, sessionDir);
    if (!await sessionDir.exists()) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }

    final attachDir = _attachmentDir(sessionDir, attachmentId);
    await _assertWithin(sessionDir, attachDir);
    if (await FileSystemEntity.isLink(attachDir.path) ||
        await attachDir.exists()) {
      if (await FileSystemEntity.isLink(attachDir.path)) {
        throw const PlayLocalPhotoStoreException(
          PlayLocalPhotoLimits.genericAttachFailurePt,
        );
      }
      throw const PlayLocalPhotoIdCollisionException();
    }

    await attachDir.create(recursive: true);
    await _rejectIfLink(attachDir.path);
    final originalName = _originalName(mimeType);
    final original = File(p.join(attachDir.path, originalName));
    final thumb = File(
      p.join(attachDir.path, PlayLocalPhotoLimits.thumbFileName),
    );
    await _assertWithin(attachDir, original);
    await _assertWithin(attachDir, thumb);

    final originalPartial = File(
      '${original.path}${PlayLocalPhotoLimits.partialSuffix}',
    );
    final thumbPartial = File(
      '${thumb.path}${PlayLocalPhotoLimits.partialSuffix}',
    );

    try {
      await originalPartial.writeAsBytes(originalBytes, flush: true);
      await originalPartial.rename(original.path);
      await thumbPartial.writeAsBytes(thumbnailPngBytes, flush: true);
      await thumbPartial.rename(thumb.path);
      await _rejectIfLink(original.path);
      await _rejectIfLink(thumb.path);
    } catch (e) {
      await _safeDelete(originalPartial);
      await _safeDelete(thumbPartial);
      await _safeDelete(original);
      await _safeDelete(thumb);
      await _safeDeleteDir(attachDir);
      if (e is PlayLocalPhotoException) rethrow;
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }

    if (!await original.exists() ||
        !await thumb.exists() ||
        await original.length() <= 0 ||
        await thumb.length() <= 0) {
      await deleteAttachment(sessionId: sessionId, attachmentId: attachmentId);
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }
  }

  @override
  Future<Uint8List> readThumbnailBytes({
    required String sessionId,
    required String attachmentId,
  }) async {
    final file = await _thumbFile(sessionId, attachmentId);
    await _rejectIfLink(file.path);
    return file.readAsBytes();
  }

  @override
  Future<bool> attachmentExists({
    required String sessionId,
    required String attachmentId,
  }) async {
    try {
      final root = await _root();
      final sessionDir = _sessionDir(root, sessionId);
      await _assertLexicalWithin(root, sessionDir);
      final dir = _attachmentDir(sessionDir, attachmentId);
      await _assertLexicalWithin(sessionDir, dir);
      if (await FileSystemEntity.isLink(dir.path)) return false;
      return dir.exists();
    } on PlayLocalPhotoException {
      return false;
    }
  }

  @override
  Future<void> deleteAttachment({
    required String sessionId,
    required String attachmentId,
  }) async {
    try {
      final root = await _root();
      final sessionDir = _sessionDir(root, sessionId);
      await _assertLexicalWithin(root, sessionDir);
      final attachDir = _attachmentDir(sessionDir, attachmentId);
      await _assertLexicalWithin(sessionDir, attachDir);
      if (await FileSystemEntity.isLink(attachDir.path)) {
        // Remove the link entry only — never follow into an external target.
        await Link(attachDir.path).delete();
        return;
      }
      if (await attachDir.exists()) {
        await _deleteTreeWithoutFollowingLinks(attachDir);
      }
    } on PlayLocalPhotoException {
      // Invalid ids — no I/O.
    } catch (_) {
      // Absorbed — purge recovers leftovers.
    }
  }

  @override
  Future<void> purgeSession(String sessionId) async {
    try {
      final root = await _root();
      final dir = _sessionDir(root, sessionId);
      await _assertLexicalWithin(root, dir);
      if (await FileSystemEntity.isLink(dir.path)) {
        await Link(dir.path).delete();
        return;
      }
      if (await dir.exists()) {
        await _deleteTreeWithoutFollowingLinks(dir);
      }
    } catch (_) {
      // Absorbed.
    }
  }

  @override
  Future<PlayLocalPhotoPurgeReport> purgeOrphans({
    required String currentSessionId,
    required DateTime now,
  }) async {
    final root = await _root();
    var sessionsDeleted = 0;
    var partialsDeleted = 0;
    final currentKey = playLocalPhotoSessionStorageKey(currentSessionId);
    final utcNow = now.toUtc();

    if (!await root.exists()) {
      return PlayLocalPhotoPurgeReport(sessionsDeleted: 0, partialsDeleted: 0);
    }

    await for (final entity in root.list(followLinks: false)) {
      if (entity is Link) {
        try {
          await entity.delete();
          sessionsDeleted++;
        } catch (_) {}
        continue;
      }
      if (entity is! Directory) continue;
      final name = p.basename(entity.path);
      if (!isPlayLocalPhotoHex16(name)) continue;
      if (name == currentKey) {
        partialsDeleted += await _purgePartialsInTree(
          entity,
          utcNow,
          PlayLocalPhotoLimits.partialTtl,
        );
        continue;
      }

      DateTime mtime;
      try {
        mtime = (await entity.stat()).modified.toUtc();
      } catch (_) {
        continue;
      }
      final age = utcNow.difference(mtime);
      if (age > PlayLocalPhotoLimits.sessionOrphanTtl) {
        try {
          await _deleteTreeWithoutFollowingLinks(entity);
          sessionsDeleted++;
        } catch (_) {}
      } else {
        partialsDeleted += await _purgePartialsInTree(
          entity,
          utcNow,
          PlayLocalPhotoLimits.partialTtl,
        );
      }
    }

    return PlayLocalPhotoPurgeReport(
      sessionsDeleted: sessionsDeleted,
      partialsDeleted: partialsDeleted,
    );
  }

  Future<int> _purgePartialsInTree(
    Directory dir,
    DateTime now,
    Duration ttl,
  ) async {
    var count = 0;
    try {
      await for (final entity in dir.list(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is Link) continue;
        if (entity is! File) continue;
        if (!entity.path.endsWith(PlayLocalPhotoLimits.partialSuffix)) {
          continue;
        }
        DateTime mtime;
        try {
          mtime = (await entity.stat()).modified.toUtc();
        } catch (_) {
          continue;
        }
        if (now.difference(mtime) > ttl) {
          try {
            await entity.delete();
            count++;
          } catch (_) {}
        }
      }
    } catch (_) {}
    return count;
  }

  Future<File> _thumbFile(String sessionId, String attachmentId) async {
    final root = await _root();
    final sessionDir = _sessionDir(root, sessionId);
    await _assertLexicalWithin(root, sessionDir);
    final dir = _attachmentDir(sessionDir, attachmentId);
    await _assertLexicalWithin(sessionDir, dir);
    if (await FileSystemEntity.isLink(dir.path)) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    }
    final file = File(p.join(dir.path, PlayLocalPhotoLimits.thumbFileName));
    await _assertLexicalWithin(dir, file);
    if (await FileSystemEntity.isLink(file.path)) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    }
    if (!await file.exists()) {
      throw const PlayLocalPhotoStoreException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    }
    return file;
  }

  Future<void> _deleteTreeWithoutFollowingLinks(Directory dir) async {
    await _rejectIfLink(dir.path);
    final children = <FileSystemEntity>[];
    await for (final entity in dir.list(followLinks: false)) {
      children.add(entity);
    }
    for (final entity in children) {
      if (entity is Link) {
        await entity.delete();
      } else if (entity is Directory) {
        await _deleteTreeWithoutFollowingLinks(entity);
      } else if (entity is File) {
        await _rejectIfLink(entity.path);
        await entity.delete();
      }
    }
    await dir.delete();
  }

  Future<void> _safeDelete(File file) async {
    try {
      if (await FileSystemEntity.isLink(file.path)) {
        await Link(file.path).delete();
        return;
      }
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> _safeDeleteDir(Directory dir) async {
    try {
      if (await FileSystemEntity.isLink(dir.path)) {
        await Link(dir.path).delete();
        return;
      }
      if (await dir.exists()) {
        await _deleteTreeWithoutFollowingLinks(dir);
      }
    } catch (_) {}
  }
}
