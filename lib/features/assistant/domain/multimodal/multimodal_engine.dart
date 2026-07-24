import 'multimodal_analysis.dart';
import 'multimodal_confidence.dart';
import 'multimodal_finding.dart';
import 'multimodal_input.dart';
import 'multimodal_input_type.dart';
import 'multimodal_observation.dart';
import 'multimodal_provider.dart';
import 'multimodal_requirement.dart';
import 'multimodal_risk.dart';
import 'multimodal_snapshot.dart';
import 'multimodal_summary.dart';

/// FEATURE-002 — local multimodal engine (read-only, deterministic, no network).
abstract class MultimodalEngine {
  MultimodalAnalysis analyzeInput(MultimodalInput input, {DateTime? at});

  List<MultimodalAnalysis> analyzeInputs(
    List<MultimodalInput> inputs, {
    DateTime? at,
  });

  List<MultimodalObservation> extractObservations(MultimodalAnalysis analysis);

  List<MultimodalRequirement> extractRequirements(MultimodalAnalysis analysis);

  List<MultimodalRisk> detectRisks(MultimodalAnalysis analysis);

  MultimodalSnapshot buildSnapshot(
    List<MultimodalAnalysis> analyses, {
    DateTime? at,
  });

  MultimodalSummary generateSummary(
    MultimodalSnapshot snapshot, {
    DateTime? at,
  });

  MultimodalAnalysis? findAnalysis(String analysisId);
}

class LocalMultimodalEngine implements MultimodalEngine {
  LocalMultimodalEngine({
    MultimodalProvider? provider,
    DateTime Function()? clock,
  }) : _provider = provider ?? const LocalDeterministicMultimodalProvider(),
       _clock = clock ?? DateTime.now;

  final MultimodalProvider _provider;
  final DateTime Function() _clock;
  final Map<String, MultimodalAnalysis> _byId = {};
  final Map<String, MultimodalAnalysis> _byInputFingerprint = {};

  Map<String, MultimodalAnalysis> get analyses => Map.unmodifiable(_byId);

  @override
  MultimodalAnalysis analyzeInput(MultimodalInput input, {DateTime? at}) {
    final fingerprint = _fingerprint(input);
    final existing = _byInputFingerprint[fingerprint];
    if (existing != null) return existing;

    final now = (at ?? _clock()).toUtc();
    final result = _dispatch(input, at: now);
    final analysis = MultimodalAnalysis(
      id: 'man-${input.id}-$fingerprint',
      input: input,
      observations: result.observations,
      findings: result.findings,
      requirements: result.requirements,
      risks: result.risks,
      limitations: result.limitations,
      status: result.status,
      generatedAt: now,
    );
    _byId[analysis.id] = analysis;
    _byInputFingerprint[fingerprint] = analysis;
    return analysis;
  }

  @override
  List<MultimodalAnalysis> analyzeInputs(
    List<MultimodalInput> inputs, {
    DateTime? at,
  }) {
    return inputs.map((i) => analyzeInput(i, at: at)).toList(growable: false);
  }

  @override
  List<MultimodalObservation> extractObservations(
    MultimodalAnalysis analysis,
  ) => List.unmodifiable(analysis.observations);

  @override
  List<MultimodalRequirement> extractRequirements(
    MultimodalAnalysis analysis,
  ) => List.unmodifiable(analysis.requirements);

  @override
  List<MultimodalRisk> detectRisks(MultimodalAnalysis analysis) =>
      List.unmodifiable(analysis.risks);

  @override
  MultimodalSnapshot buildSnapshot(
    List<MultimodalAnalysis> analyses, {
    DateTime? at,
  }) {
    final now = (at ?? _clock()).toUtc();
    final observations = <MultimodalObservation>[];
    final findings = <MultimodalFinding>[];
    final requirements = <MultimodalRequirement>[];
    final risks = <MultimodalRisk>[];
    final limitations = <String>[];
    final critical = <String>[];
    final pending = <String>[];

    for (final a in analyses) {
      observations.addAll(a.observations);
      findings.addAll(a.findings);
      requirements.addAll(a.requirements);
      risks.addAll(a.risks);
      limitations.addAll(a.limitations);
      for (final r in a.risks) {
        if (r.severity.rank >= MultimodalRiskSeverity.high.rank) {
          critical.add(r.description);
        }
      }
      for (final f in a.findings) {
        if (f.requiresUserConfirmation) pending.add(f.title);
      }
      for (final r in a.requirements) {
        if (r.confirmationStatus == MultimodalConfirmationStatus.unconfirmed) {
          pending.add('Requisito: ${r.description}');
        }
      }
    }

    final draftSummary = _buildSummary(
      analyses: analyses,
      observations: observations,
      findings: findings,
      requirements: requirements,
      risks: risks,
      limitations: limitations.toSet().toList(),
      pending: pending.toSet().toList(),
      at: now,
    );

    return MultimodalSnapshot(
      inputs: analyses.map((a) => a.input).toList(),
      analyses: List.unmodifiable(analyses),
      observations: List.unmodifiable(observations),
      findings: List.unmodifiable(findings),
      requirements: List.unmodifiable(requirements),
      risks: List.unmodifiable(risks),
      criticalItems: List.unmodifiable(critical.toSet().toList()),
      pendingConfirmations: List.unmodifiable(pending.toSet().toList()),
      limitations: List.unmodifiable(limitations.toSet().toList()),
      summary: draftSummary,
      generatedAt: now,
    );
  }

  @override
  MultimodalSummary generateSummary(
    MultimodalSnapshot snapshot, {
    DateTime? at,
  }) {
    return snapshot.summary;
  }

  @override
  MultimodalAnalysis? findAnalysis(String analysisId) => _byId[analysisId];

  MultimodalProviderResult _dispatch(MultimodalInput input, {DateTime? at}) {
    switch (input.type) {
      case MultimodalInputType.image:
      case MultimodalInputType.photo:
        return _provider.analyzeImageReference(input, at: at);
      case MultimodalInputType.audio:
        return _provider.analyzeAudioReference(input, at: at);
      case MultimodalInputType.transcript:
        return _provider.analyzeTranscript(input, at: at);
      case MultimodalInputType.textAttachment:
      case MultimodalInputType.documentReference:
        return _provider.analyzeTextAttachment(input, at: at);
      case MultimodalInputType.unknown:
        return MultimodalProviderResult(
          status: MultimodalAnalysisStatus.unsupported,
          observations: const [],
          findings: [
            MultimodalFinding(
              id: 'mf-unknown-${input.id}',
              type: MultimodalFindingType.unsupportedContent,
              title: 'Tipo de input desconhecido',
              description: 'Tipo UNKNOWN não é interpretado nesta fase.',
              confidence: MultimodalConfidence(
                score: 0.9,
                basis: 'tipo unknown',
              ),
              requiresUserConfirmation: true,
            ),
          ],
          requirements: const [],
          risks: [
            MultimodalRisk(
              id: 'mr-unknown-${input.id}',
              type: MultimodalRiskType.unsupportedFormat,
              severity: MultimodalRiskSeverity.info,
              confidence: MultimodalConfidence(
                score: 0.9,
                basis: 'unknown type',
              ),
              description: 'Formato/tipo não suportado.',
            ),
          ],
          limitations: const ['Input UNKNOWN — sem análise de mídia.'],
        );
    }
  }

  MultimodalSummary _buildSummary({
    required List<MultimodalAnalysis> analyses,
    required List<MultimodalObservation> observations,
    required List<MultimodalFinding> findings,
    required List<MultimodalRequirement> requirements,
    required List<MultimodalRisk> risks,
    required List<String> limitations,
    required List<String> pending,
    required DateTime at,
  }) {
    final inputs = analyses.map((a) => a.input).toList();
    final image = inputs
        .where(
          (i) =>
              i.type == MultimodalInputType.image ||
              i.type == MultimodalInputType.photo,
        )
        .length;
    final audio = inputs
        .where((i) => i.type == MultimodalInputType.audio)
        .length;
    final transcript = inputs
        .where((i) => i.type == MultimodalInputType.transcript)
        .length;
    final critical = risks
        .where((r) => r.severity.rank >= MultimodalRiskSeverity.high.rank)
        .length;

    String status = 'ANALYZED';
    if (analyses.any((a) => a.status == MultimodalAnalysisStatus.failed)) {
      status = 'FAILED';
    } else if (analyses.any(
      (a) => a.status == MultimodalAnalysisStatus.needsConfirmation,
    )) {
      status = 'NEEDS_CONFIRMATION';
    } else if (analyses.every(
      (a) => a.status == MultimodalAnalysisStatus.unsupported,
    )) {
      status = 'UNSUPPORTED';
    }

    final main = findings.take(3).map((f) => f.title).toList();
    final next = pending.isNotEmpty
        ? 'Confirmar com o usuário os itens pendentes antes de alimentar Context/Memory.'
        : 'Nenhuma confirmação pendente — ainda assim não escrever em outros domínios nesta feature.';

    final confScore = observations.isEmpty
        ? 0.35
        : (observations.map((o) => o.confidence.score).reduce((a, b) => a + b) /
              observations.length);

    return MultimodalSummary(
      overallStatus: status,
      totalInputs: inputs.length,
      imageInputs: image,
      audioInputs: audio,
      transcriptInputs: transcript,
      observationCount: observations.length,
      requirementCount: requirements.length,
      riskCount: risks.length,
      criticalRiskCount: critical,
      pendingConfirmationCount: pending.length,
      mainFindings: main,
      limitations: limitations,
      nextSuggestedStep: next,
      confidence: MultimodalConfidence(
        score: confScore > 0.79 ? 0.79 : confScore,
        basis: 'média das observações (inferências capped)',
      ),
      generatedAt: at,
    );
  }

  String _fingerprint(MultimodalInput input) {
    // Deterministic idempotency key — never includes bytes.
    final text = input.combinedText;
    final tags = input.metadata.tags.join(',');
    return '${input.type.labelPt}|${input.id}|${text.hashCode}|$tags';
  }
}
