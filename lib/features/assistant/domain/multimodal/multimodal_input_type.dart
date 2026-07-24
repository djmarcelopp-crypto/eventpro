/// FEATURE-002 — multimodal input kinds (references only; never bytes required).
enum MultimodalInputType {
  image,
  photo,
  audio,
  transcript,
  textAttachment,
  documentReference,
  unknown,
}

extension MultimodalInputTypeLabel on MultimodalInputType {
  String get labelPt => switch (this) {
    MultimodalInputType.image => 'IMAGE',
    MultimodalInputType.photo => 'PHOTO',
    MultimodalInputType.audio => 'AUDIO',
    MultimodalInputType.transcript => 'TRANSCRIPT',
    MultimodalInputType.textAttachment => 'TEXT_ATTACHMENT',
    MultimodalInputType.documentReference => 'DOCUMENT_REFERENCE',
    MultimodalInputType.unknown => 'UNKNOWN',
  };
}
