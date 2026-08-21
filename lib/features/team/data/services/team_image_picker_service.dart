import '../../../../core/media/models/app_image_pick_result.dart';

/// Picker contract for team member photos.
abstract class TeamImagePickerService {
  Future<AppImagePickResult?> pickImage();
}
