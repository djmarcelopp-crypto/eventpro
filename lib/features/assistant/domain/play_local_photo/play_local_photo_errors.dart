/// RC-MM-PHOTO-001 — typed failures (no paths / filenames in messages).
sealed class PlayLocalPhotoException implements Exception {
  const PlayLocalPhotoException(this.messagePt);
  final String messagePt;

  @override
  String toString() => 'PlayLocalPhotoException($messagePt)';
}

final class PlayLocalPhotoValidationException extends PlayLocalPhotoException {
  const PlayLocalPhotoValidationException(super.messagePt);
}

final class PlayLocalPhotoDecodeException extends PlayLocalPhotoException {
  const PlayLocalPhotoDecodeException(super.messagePt);
}

final class PlayLocalPhotoStoreException extends PlayLocalPhotoException {
  const PlayLocalPhotoStoreException(super.messagePt);
}

final class PlayLocalPhotoIdCollisionException extends PlayLocalPhotoException {
  const PlayLocalPhotoIdCollisionException()
    : super('Não foi possível reservar um identificador local para a foto.');
}

final class PlayLocalPhotoInvalidIdException extends PlayLocalPhotoException {
  const PlayLocalPhotoInvalidIdException()
    : super('Identificador de foto local inválido.');
}
