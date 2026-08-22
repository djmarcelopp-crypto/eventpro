import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/media/services/app_image_memory_cache.dart';
import '../data/services/equipment_image_picker_service.dart';
import '../data/services/equipment_image_storage_service.dart';
import '../data/services/file_picker_equipment_image_picker_service.dart';
import '../data/services/image_picker_equipment_image_picker_service.dart';
import '../data/services/local_equipment_image_storage_service.dart';

final equipmentImageMemoryCacheProvider =
    Provider<AppImageMemoryCache>((ref) {
      return AppImageMemoryCache();
    });

final equipmentImagePickerProvider =
    Provider<EquipmentImagePickerService>((ref) {
      if (Platform.isAndroid || Platform.isIOS) {
        return ImagePickerEquipmentImagePickerService();
      }

      return FilePickerEquipmentImagePickerService();
    });

final equipmentImageStorageProvider =
    Provider<EquipmentImageStorageService>((ref) {
      return LocalEquipmentImageStorageService(
        cache: ref.watch(equipmentImageMemoryCacheProvider),
      );
    });
