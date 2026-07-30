import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_local_photo/play_local_photo.dart';
import 'package:eventpro/features/assistant/services/file_picker_play_local_photo_picker.dart';
import 'package:eventpro/features/assistant/services/play_local_photo_ingest_service.dart';
import 'package:eventpro/features/assistant/services/temp_play_local_photo_store.dart';

/// App composition root for PLAY local photo attach (RC-MM-PHOTO-001).
final playLocalPhotoIdGeneratorProvider = Provider<PlayLocalPhotoIdGenerator>(
  (ref) => SecurePlayLocalPhotoIdGenerator(),
);

final playLocalPhotoStoreProvider = Provider<PlayLocalPhotoStorePort>(
  (ref) => TempPlayLocalPhotoStore(
    idGenerator: ref.watch(playLocalPhotoIdGeneratorProvider),
  ),
);

final playLocalPhotoPickerProvider = Provider<PlayLocalPhotoPickerPort>(
  (ref) => FilePickerPlayLocalPhotoPicker(),
);

final playLocalPhotoIngestProvider = Provider<PlayLocalPhotoIngestService>(
  (ref) => PlayLocalPhotoIngestService(
    store: ref.watch(playLocalPhotoStoreProvider),
    idGenerator: ref.watch(playLocalPhotoIdGeneratorProvider),
  ),
);
