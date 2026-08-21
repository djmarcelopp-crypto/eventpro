import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/services/app_image_memory_cache.dart';
import '../data/services/file_picker_team_image_picker_service.dart';
import '../data/services/image_picker_team_image_picker_service.dart';
import '../data/services/local_team_image_storage_service.dart';
import '../data/services/team_image_picker_service.dart';
import '../data/services/team_image_storage_service.dart';

final teamImageMemoryCacheProvider = Provider<AppImageMemoryCache>((ref) {
  return AppImageMemoryCache();
});

final teamImagePickerProvider = Provider<TeamImagePickerService>((ref) {
  if (Platform.isAndroid || Platform.isIOS) {
    return ImagePickerTeamImagePickerService();
  }

  return FilePickerTeamImagePickerService();
});

final teamImageStorageProvider = Provider<TeamImageStorageService>((ref) {
  return LocalTeamImageStorageService(
    cache: ref.watch(teamImageMemoryCacheProvider),
  );
});
