import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

import '../domain/play_local_photo/play_local_photo.dart';

/// Production picker — reads bytes only; never moves/deletes the user file.
class FilePickerPlayLocalPhotoPicker implements PlayLocalPhotoPickerPort {
  static const _allowedExtensions = ['jpg', 'jpeg', 'png'];

  @override
  Future<PlayLocalPhotoPickResult?> pick() async {
    FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: _allowedExtensions,
        withData: true,
      );
    } on PlatformException {
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    } catch (_) {
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.genericAttachFailurePt,
      );
    }

    if (result == null || result.files.isEmpty) {
      return null;
    }

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      throw const PlayLocalPhotoValidationException(
        PlayLocalPhotoLimits.corruptImagePt,
      );
    }

    final ext = (file.extension ?? 'jpg').toLowerCase();
    return PlayLocalPhotoPickResult(
      bytes: Uint8List.fromList(bytes),
      suggestedExtension: ext == 'jpeg' ? 'jpg' : ext,
    );
  }
}
