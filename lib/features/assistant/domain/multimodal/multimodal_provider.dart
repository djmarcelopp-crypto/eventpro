import 'multimodal_analysis.dart';
import 'multimodal_confidence.dart';
import 'multimodal_finding.dart';
import 'multimodal_input.dart';
import 'multimodal_input_type.dart';
import 'multimodal_observation.dart';
import 'multimodal_observation_type.dart';
import 'multimodal_requirement.dart';
import 'multimodal_risk.dart';

/// Result bundle from a multimodal provider (deterministic / local).
class MultimodalProviderResult {
  const MultimodalProviderResult({
    required this.status,
    required this.observations,
    required this.findings,
    required this.requirements,
    required this.risks,
    required this.limitations,
  });

  final MultimodalAnalysisStatus status;
  final List<MultimodalObservation> observations;
  final List<MultimodalFinding> findings;
  final List<MultimodalRequirement> requirements;
  final List<MultimodalRisk> risks;
  final List<String> limitations;
}

/// FEATURE-002 — provider contract for future external adapters.
abstract class MultimodalProvider {
  MultimodalProviderResult analyzeImageReference(
    MultimodalInput input, {
    DateTime? at,
  });

  MultimodalProviderResult analyzeAudioReference(
    MultimodalInput input, {
    DateTime? at,
  });

  MultimodalProviderResult analyzeTranscript(
    MultimodalInput input, {
    DateTime? at,
  });

  MultimodalProviderResult analyzeTextAttachment(
    MultimodalInput input, {
    DateTime? at,
  });
}

/// Local deterministic provider — never sees/hears real media.
class LocalDeterministicMultimodalProvider implements MultimodalProvider {
  const LocalDeterministicMultimodalProvider();

  @override
  MultimodalProviderResult analyzeImageReference(
    MultimodalInput input, {
    DateTime? at,
  }) {
    return _fromTextualHints(
      input,
      at: at,
      mediaKind: 'imagem/foto',
      emptyLimitation:
          'O arquivo foi registrado, porém o provider local não interpreta mídia real.',
      emptyFindingTitle: 'Imagem sem descrição utilizável',
    );
  }

  @override
  MultimodalProviderResult analyzeAudioReference(
    MultimodalInput input, {
    DateTime? at,
  }) {
    return _fromTextualHints(
      input,
      at: at,
      mediaKind: 'áudio',
      emptyLimitation:
          'Áudio sem transcrição não é interpretado. Nenhuma escuta real foi realizada.',
      emptyFindingTitle: 'Áudio sem transcrição',
    );
  }

  @override
  MultimodalProviderResult analyzeTranscript(
    MultimodalInput input, {
    DateTime? at,
  }) {
    return _fromTextualHints(
      input,
      at: at,
      mediaKind: 'transcrição',
      emptyLimitation:
          'Transcrição vazia — sem conteúdo textual para analisar.',
      emptyFindingTitle: 'Transcrição vazia',
      treatAsExplicit: true,
    );
  }

  @override
  MultimodalProviderResult analyzeTextAttachment(
    MultimodalInput input, {
    DateTime? at,
  }) {
    return _fromTextualHints(
      input,
      at: at,
      mediaKind: 'anexo textual',
      emptyLimitation: 'Anexo textual sem conteúdo.',
      emptyFindingTitle: 'Anexo sem texto',
      treatAsExplicit: true,
    );
  }

  MultimodalProviderResult _fromTextualHints(
    MultimodalInput input, {
    DateTime? at,
    required String mediaKind,
    required String emptyLimitation,
    required String emptyFindingTitle,
    bool treatAsExplicit = false,
  }) {
    final now = (at ?? DateTime.now()).toUtc();
    if (!input.hasUsableText) {
      final status =
          input.type == MultimodalInputType.image ||
              input.type == MultimodalInputType.photo ||
              input.type == MultimodalInputType.audio
          ? MultimodalAnalysisStatus.needsConfirmation
          : MultimodalAnalysisStatus.unsupported;
      return MultimodalProviderResult(
        status: status,
        observations: const [],
        findings: [
          MultimodalFinding(
            id: 'mf-empty-${input.id}',
            type: MultimodalFindingType.unsupportedContent,
            title: emptyFindingTitle,
            description:
                'Não há providedText/notes/tags suficientes. '
                'O provider local não interpreta $mediaKind real.',
            confidence: MultimodalConfidence(
              score: 0.9,
              basis: 'ausência de texto utilizável',
            ),
            requiresUserConfirmation: true,
          ),
          MultimodalFinding(
            id: 'mf-limit-${input.id}',
            type: MultimodalFindingType.qualityLimitation,
            title: 'Limitação do provider local',
            description: emptyLimitation,
            confidence: MultimodalConfidence(
              score: 0.95,
              basis: 'política FEATURE-002',
            ),
            requiresUserConfirmation: true,
          ),
        ],
        requirements: const [],
        risks: [
          MultimodalRisk(
            id: 'mr-incomplete-${input.id}',
            type: MultimodalRiskType.incompleteInformation,
            severity: MultimodalRiskSeverity.medium,
            confidence: MultimodalConfidence.inferred(
              basis: 'sem texto',
              score: 0.7,
            ),
            description:
                'Informações insuficientes a partir da referência de $mediaKind.',
          ),
          MultimodalRisk(
            id: 'mr-unsupported-${input.id}',
            type: MultimodalRiskType.unsupportedFormat,
            severity: MultimodalRiskSeverity.info,
            confidence: MultimodalConfidence(
              score: 0.9,
              basis: 'provider local',
            ),
            description:
                'Formato de mídia real não é suportado nesta fase (sem visão/STT).',
          ),
        ],
        limitations: [
          emptyLimitation,
          'Nenhuma visão, OCR, speech-to-text ou IA externa foi usada.',
        ],
      );
    }

    final text = input.combinedText;
    final lower = text.toLowerCase();
    final observations = <MultimodalObservation>[];
    final findings = <MultimodalFinding>[];
    final requirements = <MultimodalRequirement>[];
    final risks = <MultimodalRisk>[];
    final limitations = <String>[
      'Análise baseada apenas em texto/metadados fornecidos — sem interpretação real de mídia.',
    ];
    var seq = 0;

    void obs(
      MultimodalObservationType type,
      String description,
      String evidence,
      MultimodalConfidence confidence,
    ) {
      seq++;
      observations.add(
        MultimodalObservation(
          id: 'mo-$seq-${input.id}',
          type: type,
          description: description,
          confidence: confidence,
          sourceInputId: input.id,
          evidence: evidence,
          createdAt: now,
        ),
      );
    }

    MultimodalConfidence conf(String basis, {bool explicit = false}) {
      if (explicit || treatAsExplicit) {
        return MultimodalConfidence.explicitUser(basis: basis);
      }
      return MultimodalConfidence.inferred(basis: basis);
    }

    if (lower.contains('led') || lower.contains('painel')) {
      obs(
        MultimodalObservationType.equipment,
        'Menção a painel/LED no conteúdo fornecido.',
        'Texto fornecido contém referência a LED/painel.',
        conf('palavra-chave led/painel', explicit: treatAsExplicit),
      );
      requirements.add(
        MultimodalRequirement(
          id: 'mreq-led-${input.id}',
          type: MultimodalRequirementType.equipment,
          description: 'Painel de LED solicitado/mencionado.',
          confidence: conf('led', explicit: treatAsExplicit),
          sourceObservationIds: ['mo-$seq-${input.id}'],
        ),
      );
    }
    if (lower.contains('gerador') || lower.contains('generator')) {
      obs(
        MultimodalObservationType.electrical,
        'Menção a gerador/energia.',
        'Texto fornecido contém gerador.',
        conf('palavra-chave gerador', explicit: treatAsExplicit),
      );
      requirements.add(
        MultimodalRequirement(
          id: 'mreq-gen-${input.id}',
          type: MultimodalRequirementType.power,
          description: 'Gerador mencionado no conteúdo fornecido.',
          confidence: conf('gerador', explicit: treatAsExplicit),
          sourceObservationIds: ['mo-$seq-${input.id}'],
        ),
      );
      risks.add(
        MultimodalRisk(
          id: 'mr-elec-${input.id}',
          type: MultimodalRiskType.electricalConcern,
          severity: MultimodalRiskSeverity.medium,
          confidence: MultimodalConfidence.inferred(
            basis: 'menção elétrica sem detalhes',
            score: 0.5,
          ),
          description:
              'Existe possível risco elétrico, mas a evidência é insuficiente.',
          sourceObservationIds: ['mo-$seq-${input.id}'],
        ),
      );
    }
    if (lower.contains('acesso') &&
        (lower.contains('estreito') ||
            lower.contains('apertado') ||
            lower.contains('limitado'))) {
      obs(
        MultimodalObservationType.access,
        'A descrição indica acesso estreito/limitado para carga.',
        'Texto menciona acesso estreito/limitado.',
        conf('acesso estreito', explicit: treatAsExplicit),
      );
      risks.add(
        MultimodalRisk(
          id: 'mr-access-${input.id}',
          type: MultimodalRiskType.accessLimitation,
          severity: MultimodalRiskSeverity.high,
          confidence: MultimodalConfidence.inferred(
            basis: 'acesso estreito',
            score: 0.65,
          ),
          description: 'A descrição da foto indica acesso estreito para carga.',
          sourceObservationIds: ['mo-$seq-${input.id}'],
        ),
      );
      requirements.add(
        MultimodalRequirement(
          id: 'mreq-access-${input.id}',
          type: MultimodalRequirementType.access,
          description: 'Avaliar logística de acesso para carga.',
          confidence: conf('acesso', explicit: treatAsExplicit),
          sourceObservationIds: ['mo-$seq-${input.id}'],
        ),
      );
    }
    if (lower.contains('palco') || lower.contains('stage')) {
      obs(
        MultimodalObservationType.stage,
        'Menção a palco/estrutura de palco.',
        'Texto contém palco/stage.',
        conf('palco', explicit: treatAsExplicit),
      );
      if (!lower.contains('metro') &&
          !lower.contains('m²') &&
          !lower.contains('dimens')) {
        findings.add(
          MultimodalFinding(
            id: 'mf-dim-${input.id}',
            type: MultimodalFindingType.missingInformation,
            title: 'Dimensões do palco ausentes',
            description:
                'Não há informações suficientes para determinar as dimensões do palco.',
            confidence: MultimodalConfidence.inferred(
              basis: 'palco sem medidas',
              score: 0.7,
            ),
            relatedObservationIds: ['mo-$seq-${input.id}'],
            requiresUserConfirmation: true,
          ),
        );
        risks.add(
          MultimodalRisk(
            id: 'mr-meas-${input.id}',
            type: MultimodalRiskType.missingMeasurements,
            severity: MultimodalRiskSeverity.medium,
            confidence: MultimodalConfidence.inferred(
              basis: 'sem medidas',
              score: 0.68,
            ),
            description: 'Medidas do palco não constam no conteúdo fornecido.',
            sourceObservationIds: ['mo-$seq-${input.id}'],
          ),
        );
      }
    }
    if (lower.contains('chuva') ||
        lower.contains('externo') ||
        lower.contains('outdoor')) {
      obs(
        MultimodalObservationType.weatherCondition,
        'Ambiente externo / exposição climática mencionada.',
        'Texto contém externo/chuva/outdoor.',
        conf('ambiente externo', explicit: treatAsExplicit),
      );
      risks.add(
        MultimodalRisk(
          id: 'mr-weather-${input.id}',
          type: MultimodalRiskType.weatherExposure,
          severity: MultimodalRiskSeverity.medium,
          confidence: MultimodalConfidence.inferred(
            basis: 'externo',
            score: 0.55,
          ),
          description: 'Possível exposição climática — confirmar proteção.',
          sourceObservationIds: ['mo-$seq-${input.id}'],
        ),
      );
    }

    if (observations.isEmpty) {
      obs(
        MultimodalObservationType.unknown,
        'Conteúdo textual registrado sem palavras-chave operacionais específicas.',
        'Texto fornecido presente, sem matches de domínio.',
        MultimodalConfidence.inferred(basis: 'texto genérico', score: 0.4),
      );
      findings.add(
        MultimodalFinding(
          id: 'mf-possible-${input.id}',
          type: MultimodalFindingType.possibleInformation,
          title: 'Conteúdo textual genérico',
          description:
              'O material precisa de confirmação antes de alimentar o orçamento.',
          confidence: MultimodalConfidence.inferred(
            basis: 'genérico',
            score: 0.5,
          ),
          relatedObservationIds: ['mo-$seq-${input.id}'],
          requiresUserConfirmation: true,
        ),
      );
    } else {
      findings.add(
        MultimodalFinding(
          id: 'mf-confirm-${input.id}',
          type: MultimodalFindingType.requiresConfirmation,
          title: 'Confirmação do usuário necessária',
          description:
              'O material precisa de confirmação antes de alimentar o orçamento.',
          confidence: MultimodalConfidence(
            score: 0.88,
            basis: 'política de confirmação FEATURE-002',
          ),
          relatedObservationIds: observations.map((o) => o.id).toList(),
          requiresUserConfirmation: true,
        ),
      );
      if (treatAsExplicit &&
          (lower.contains('led') || lower.contains('gerador'))) {
        findings.add(
          MultimodalFinding(
            id: 'mf-audio-${input.id}',
            type: MultimodalFindingType.confirmedInformation,
            title: 'Informação fornecida no texto/transcrição',
            description: lower.contains('led') && lower.contains('gerador')
                ? 'O áudio informa que o cliente deseja painel de LED e gerador.'
                : 'Conteúdo textual informa requisitos mencionados pelo cliente.',
            confidence: MultimodalConfidence.explicitUser(
              basis: 'texto explícito do usuário',
            ),
            relatedObservationIds: observations.map((o) => o.id).toList(),
            requiresUserConfirmation: true,
          ),
        );
      }
    }

    // Requirements always stay UNCONFIRMED in this feature.
    final lockedReqs = requirements
        .map(
          (r) => MultimodalRequirement(
            id: r.id,
            type: r.type,
            description: r.description,
            quantity: r.quantity,
            unit: r.unit,
            mandatory: r.mandatory,
            confidence: r.confidence,
            sourceObservationIds: r.sourceObservationIds,
            confirmationStatus: MultimodalConfirmationStatus.unconfirmed,
          ),
        )
        .toList();

    return MultimodalProviderResult(
      status: MultimodalAnalysisStatus.needsConfirmation,
      observations: List.unmodifiable(observations),
      findings: List.unmodifiable(findings),
      requirements: List.unmodifiable(lockedReqs),
      risks: List.unmodifiable(risks),
      limitations: List.unmodifiable(limitations),
    );
  }
}
