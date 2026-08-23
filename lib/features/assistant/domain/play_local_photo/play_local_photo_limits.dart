/// RC-MM-PHOTO-001 — closed size / geometry / TTL / UX constants.
abstract final class PlayLocalPhotoLimits {
  static const int maxBytes = 10 * 1024 * 1024;
  static const int maxEdgePx = 8192;
  static const int maxTotalPixels = 40000000;
  static const int thumbnailMaxEdgePx = 512;
  static const Duration sessionOrphanTtl = Duration(hours: 24);
  static const Duration partialTtl = Duration(hours: 1);
  static const int maxIdCollisionRetries = 3;

  static const String rootDirectoryName = 'eventpro_play_photo';
  static const String originalBaseName = 'original';
  static const String thumbFileName = 'thumb.png';
  static const String partialSuffix = '.partial';

  /// Internal pipeline marker — never shown in [displayText] / user bubble text.
  static const String pipelineMarker = '[playLocalPhoto:attached]';

  static const String userDisclaimerPt =
      'Foto anexada localmente — conteúdo ainda não interpretado pelo DJ PRO AI';

  static const String uninterpretedReplyPt =
      'Recebi a foto anexada localmente. O DJ PRO AI ainda não interpreta o '
      'conteúdo da imagem.';

  static const String dimensionsTooLargePt =
      'A imagem é grande demais para anexar com segurança no DJ PRO AI.';

  static const String corruptImagePt =
      'Não foi possível ler a imagem. Tente outro arquivo.';

  static const String genericAttachFailurePt =
      'Não foi possível anexar a foto. Tente outro arquivo.';
}
