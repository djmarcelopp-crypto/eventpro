import 'multimodal_asset.dart';
import 'multimodal_input_type.dart';
import 'multimodal_metadata.dart';
import 'multimodal_source.dart';

/// FEATURE-002 — multimodal input reference (bytes never required).
class MultimodalInput {
  const MultimodalInput({
    required this.id,
    required this.type,
    required this.source,
    required this.createdAt,
    this.asset,
    this.metadata = const MultimodalMetadata(),
    this.providedText,
    this.correlationId,
  });

  final String id;
  final MultimodalInputType type;
  final MultimodalSource source;
  final MultimodalAsset? asset;
  final MultimodalMetadata metadata;
  final String? providedText;
  final DateTime createdAt;
  final String? correlationId;

  bool get hasUsableText {
    final t = providedText?.trim();
    if (t != null && t.isNotEmpty) return true;
    final n = metadata.notes?.trim();
    if (n != null && n.isNotEmpty) return true;
    return metadata.tags.isNotEmpty;
  }

  String get combinedText {
    final parts = <String>[
      if (providedText != null && providedText!.trim().isNotEmpty)
        providedText!.trim(),
      if (metadata.notes != null && metadata.notes!.trim().isNotEmpty)
        metadata.notes!.trim(),
      if (metadata.tags.isNotEmpty) metadata.tags.join(' '),
    ];
    return parts.join(' ').trim();
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'type': type.labelPt,
    'source': source.labelPt,
    'asset': asset?.toDeterministicMap(),
    'metadata': metadata.toDeterministicMap(),
    'hasProvidedText': providedText != null && providedText!.trim().isNotEmpty,
    'providedTextLength': providedText?.length ?? 0,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'correlationId': correlationId,
    'requiresBytes': false,
    'opensCamera': false,
    'recordsAudio': false,
    'usesNetwork': false,
  };
}
