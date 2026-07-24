/// FEATURE-002 — optional metadata (never reads EXIF / GPS / real media).
class MultimodalMetadata {
  const MultimodalMetadata({
    this.width,
    this.height,
    this.duration,
    this.orientation,
    this.language,
    this.recordedAt,
    this.capturedAt,
    this.device,
    this.locationDescription,
    this.author,
    this.tags = const [],
    this.notes,
  });

  final int? width;
  final int? height;
  final Duration? duration;
  final String? orientation;
  final String? language;
  final DateTime? recordedAt;
  final DateTime? capturedAt;
  final String? device;
  final String? locationDescription;
  final String? author;
  final List<String> tags;
  final String? notes;

  Map<String, Object?> toDeterministicMap() => {
    'width': width,
    'height': height,
    'durationMs': duration?.inMilliseconds,
    'orientation': orientation,
    'language': language,
    'recordedAt': recordedAt?.toUtc().toIso8601String(),
    'capturedAt': capturedAt?.toUtc().toIso8601String(),
    'device': device,
    'locationDescription': locationDescription,
    'author': author,
    'tags': tags,
    'notes': notes,
    'readsExif': false,
    'usesGeolocation': false,
    'inspectsMedia': false,
  };
}
