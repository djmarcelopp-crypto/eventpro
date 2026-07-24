/// FEATURE-002 — how a multimodal input was provided (metadata only).
enum MultimodalSource {
  userUpload,
  camera,
  microphone,
  file,
  conversation,
  erpAttachment,
  externalReference,
  system,
  unknown,
}

extension MultimodalSourceLabel on MultimodalSource {
  String get labelPt => switch (this) {
    MultimodalSource.userUpload => 'USER_UPLOAD',
    MultimodalSource.camera => 'CAMERA',
    MultimodalSource.microphone => 'MICROPHONE',
    MultimodalSource.file => 'FILE',
    MultimodalSource.conversation => 'CONVERSATION',
    MultimodalSource.erpAttachment => 'ERP_ATTACHMENT',
    MultimodalSource.externalReference => 'EXTERNAL_REFERENCE',
    MultimodalSource.system => 'SYSTEM',
    MultimodalSource.unknown => 'UNKNOWN',
  };
}
