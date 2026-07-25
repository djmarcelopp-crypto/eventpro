import 'play_ai_consent_destination.dart';
import 'play_ai_consent_pack_projection.dart';
import 'play_ai_consent_policy.dart';
import 'play_ai_consent_stable_digest.dart';
import 'play_ai_consent_types.dart';

/// FEATURE-022 — structural AI disclosure (no pack business text).
class PlayAiDisclosure {
  factory PlayAiDisclosure({
    required PlayAiConsentPackProjection projection,
    required PlayAiConsentDestination destination,
  }) {
    final material =
        '${projection.packId}|${destination.id}|'
        '${PlayAiConsentPolicy.policyVersion}|'
        '${projection.budgetVersion}|'
        '${projection.entryKindHistogramCanon}|'
        '${projection.supportHistogramCanon}|'
        '${projection.structuralCountersCanon}|'
        '${projection.limitationFlagsCanon}';
    return PlayAiDisclosure._(
      id: 'paim|${playAiConsentStableDigest(material)}',
      playMessageId: projection.playMessageId,
      correlationId: projection.correlationId,
      packId: projection.packId,
      destinationId: destination.id,
      policyVersion: PlayAiConsentPolicy.policyVersion,
      budgetVersion: projection.budgetVersion,
      entryKindHistogram: Map.unmodifiable(projection.entryKindHistogram),
      supportHistogram: Map.unmodifiable(projection.supportHistogram),
      entryCount: projection.entryCount,
      sourceCount: projection.sourceCount,
      totalScalars: projection.totalScalars,
      truncatedEntries: projection.truncatedEntries,
      hasLimitations: projection.hasLimitations,
      hasTruncatedEntries: projection.hasTruncatedEntries,
      destination: destination,
    );
  }

  const PlayAiDisclosure._({
    required this.id,
    required this.playMessageId,
    required this.correlationId,
    required this.packId,
    required this.destinationId,
    required this.policyVersion,
    required this.budgetVersion,
    required this.entryKindHistogram,
    required this.supportHistogram,
    required this.entryCount,
    required this.sourceCount,
    required this.totalScalars,
    required this.truncatedEntries,
    required this.hasLimitations,
    required this.hasTruncatedEntries,
    required this.destination,
  });

  final String id;
  final String playMessageId;
  final String? correlationId;
  final String packId;
  final String destinationId;
  final int policyVersion;
  final int budgetVersion;
  final Map<PlayAiConsentProjectedEntryKind, int> entryKindHistogram;
  final Map<PlayAiConsentProjectedSupport, int> supportHistogram;
  final int entryCount;
  final int sourceCount;
  final int totalScalars;
  final int truncatedEntries;
  final bool hasLimitations;
  final bool hasTruncatedEntries;
  final PlayAiConsentDestination destination;

  /// Catalog copy — no business content from pack.
  List<String> get transparencyLinesPt {
    final categories = entryKindHistogram.keys.map((k) => k.name).toList()
      ..sort();
    return [
      'Uma futura operação poderá usar IA com o pacote grounded estrutural.',
      destination.isExternal
          ? 'O processamento seria externo ao dispositivo.'
          : 'O processamento seria local.',
      if (destination.providerKey != null)
        'Provedor: ${destination.providerKey!.labelPt}.',
      if (destination.modelKey != null)
        'Modelo: ${destination.modelKey!.labelPt}.',
      if (destination.processorKey != null)
        'Processador: ${destination.processorKey!.labelPt}.',
      'Região: ${destination.region.labelPt}.',
      'Retenção: ${destination.retention.labelPt}.',
      'Treinamento: ${destination.training.labelPt}.',
      'Categorias estruturais: $categories.',
      'Quantidades: $entryCount entradas, $sourceCount fontes, '
          '$totalScalars escalares.',
      if (hasLimitations || hasTruncatedEntries)
        'Há limitações ou truncagens estruturais no pacote.',
      'Nenhum dado será enviado nesta etapa.',
      'A autorização vale para um único uso futuro.',
      'O conteúdo do pacote é dado não confiável (não é instrução de sistema).',
    ];
  }

  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'hasPlayMessageId': true,
    'hasCorrelationId': correlationId != null && correlationId!.isNotEmpty,
    'packId': packId,
    'destinationId': destinationId,
    'policyVersion': policyVersion,
    'budgetVersion': budgetVersion,
    'entryKindHistogram': Map<String, int>.fromEntries(
      (entryKindHistogram.entries.toList()
            ..sort((a, b) => a.key.name.compareTo(b.key.name)))
          .map((e) => MapEntry(e.key.name, e.value)),
    ),
    'supportHistogram': Map<String, int>.fromEntries(
      (supportHistogram.entries.toList()
            ..sort((a, b) => a.key.name.compareTo(b.key.name)))
          .map((e) => MapEntry(e.key.name, e.value)),
    ),
    'entryCount': entryCount,
    'sourceCount': sourceCount,
    'totalScalars': totalScalars,
    'truncatedEntries': truncatedEntries,
    'hasLimitations': hasLimitations,
    'hasTruncatedEntries': hasTruncatedEntries,
    'destination': destination.toDeterministicMap(),
    'causesTransmission': false,
    'invokesProvider': false,
    'contentIsUntrustedData': true,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is PlayAiDisclosure && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
