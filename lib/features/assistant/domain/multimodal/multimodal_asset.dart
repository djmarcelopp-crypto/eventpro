/// FEATURE-002 — media asset reference (never opens / downloads / persists bytes).
class MultimodalAsset {
  const MultimodalAsset({
    required this.id,
    required this.createdAt,
    this.name,
    this.mimeType,
    this.extension,
    this.sizeBytes,
    this.localReference,
    this.externalReference,
    this.checksum,
    this.available = false,
  });

  final String id;
  final String? name;
  final String? mimeType;
  final String? extension;
  final int? sizeBytes;
  final String? localReference;
  final String? externalReference;
  final String? checksum;
  final bool available;
  final DateTime createdAt;

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'name': name,
    'mimeType': mimeType,
    'extension': extension,
    'sizeBytes': sizeBytes,
    'localReference': localReference,
    'externalReference': externalReference,
    'checksum': checksum,
    'available': available,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'opensFile': false,
    'uploads': false,
    'downloads': false,
    'persistsBytes': false,
  };
}
