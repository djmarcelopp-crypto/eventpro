import '../../../../core/media/models/app_image_pick_result.dart';

/// Picker contract for equipment photos.
abstract class EquipmentImagePickerService {
  Future<AppImagePickResult?> pickImage();
}
