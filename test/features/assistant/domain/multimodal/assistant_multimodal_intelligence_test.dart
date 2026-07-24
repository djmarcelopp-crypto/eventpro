import 'package:eventpro/features/assistant/domain/multimodal/multimodal.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool_request.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool_types.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_mock_tool_executor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-002 multimodal intelligence', () {
    final now = DateTime.utc(2026, 7, 23, 1);
    DateTime clock() => now;

    MultimodalInput imageInput({
      String id = 'img-1',
      String? text,
      List<String> tags = const [],
    }) {
      return MultimodalInput(
        id: id,
        type: MultimodalInputType.image,
        source: MultimodalSource.userUpload,
        asset: MultimodalAsset(
          id: 'asset-$id',
          name: 'venue.jpg',
          mimeType: 'image/jpeg',
          extension: 'jpg',
          localReference: 'ref://venue.jpg',
          createdAt: now,
        ),
        metadata: MultimodalMetadata(tags: tags, notes: text),
        providedText: text,
        createdAt: now,
        correlationId: 'corr-1',
      );
    }

    MultimodalInput audioInput({String id = 'aud-1', String? text}) {
      return MultimodalInput(
        id: id,
        type: MultimodalInputType.audio,
        source: MultimodalSource.microphone,
        asset: MultimodalAsset(
          id: 'asset-$id',
          name: 'note.m4a',
          mimeType: 'audio/mp4',
          extension: 'm4a',
          createdAt: now,
        ),
        providedText: text,
        createdAt: now,
        correlationId: 'corr-1',
      );
    }

    test('1 creates image input without requiring bytes', () {
      final input = imageInput();
      expect(input.type.labelPt, 'IMAGE');
      expect(input.toDeterministicMap()['requiresBytes'], isFalse);
      expect(input.toDeterministicMap()['opensCamera'], isFalse);
      expect(input.asset!.toDeterministicMap()['persistsBytes'], isFalse);
    });

    test('2 creates audio input without recording', () {
      final input = audioInput();
      expect(input.type.labelPt, 'AUDIO');
      expect(input.toDeterministicMap()['recordsAudio'], isFalse);
      expect(input.toDeterministicMap()['usesNetwork'], isFalse);
    });

    test('3 analyzes transcript with textual content', () {
      final engine = LocalMultimodalEngine(clock: clock);
      final input = MultimodalInput(
        id: 'tr-1',
        type: MultimodalInputType.transcript,
        source: MultimodalSource.conversation,
        providedText: 'O cliente deseja painel de LED e gerador.',
        createdAt: now,
        correlationId: 'corr-1',
      );
      final analysis = engine.analyzeInput(input, at: now);
      expect(analysis.status, MultimodalAnalysisStatus.needsConfirmation);
      expect(analysis.observations, isNotEmpty);
      expect(
        analysis.findings.any(
          (f) => f.description.contains('LED') || f.title.contains('texto'),
        ),
        isTrue,
      );
      expect(analysis.toDeterministicMap()['interpretsRealMedia'], isFalse);
      expect(analysis.input.correlationId, 'corr-1');
    });

    test('4 image without description generates limitation', () {
      final engine = LocalMultimodalEngine(clock: clock);
      final analysis = engine.analyzeInput(imageInput(), at: now);
      expect(
        analysis.status,
        anyOf(
          MultimodalAnalysisStatus.needsConfirmation,
          MultimodalAnalysisStatus.unsupported,
        ),
      );
      expect(analysis.limitations, isNotEmpty);
      expect(
        analysis.limitations.any(
          (l) => l.contains('não interpreta mídia real'),
        ),
        isTrue,
      );
    });

    test('5 audio without transcript is not fictitiously interpreted', () {
      final engine = LocalMultimodalEngine(clock: clock);
      final analysis = engine.analyzeInput(audioInput(), at: now);
      expect(analysis.observations, isEmpty);
      expect(
        analysis.limitations.any((l) => l.contains('sem transcrição')),
        isTrue,
      );
      expect(analysis.toDeterministicMap()['interpretsRealMedia'], isFalse);
    });

    test('6 extracts observations deterministically', () {
      final engine = LocalMultimodalEngine(clock: clock);
      final input = imageInput(
        text: 'Acesso estreito para carga no local externo',
      );
      final a1 = engine.analyzeInput(input, at: now);
      final a2 = engine.analyzeInput(input, at: now);
      expect(a1.observations, isNotEmpty);
      expect(
        a1.observations.any((o) => o.type == MultimodalObservationType.access),
        isTrue,
      );
      expect(a1.id, a2.id);
      expect(a1.observations.first.evidence, isNotEmpty);
    });

    test('7 requirements remain UNCONFIRMED', () {
      final engine = LocalMultimodalEngine(clock: clock);
      final analysis = engine.analyzeInput(
        MultimodalInput(
          id: 'tr-2',
          type: MultimodalInputType.transcript,
          source: MultimodalSource.conversation,
          providedText: 'Precisamos de LED e gerador no evento.',
          createdAt: now,
        ),
        at: now,
      );
      expect(analysis.requirements, isNotEmpty);
      expect(
        analysis.requirements.every(
          (r) =>
              r.confirmationStatus == MultimodalConfirmationStatus.unconfirmed,
        ),
        isTrue,
      );
      expect(
        analysis.requirements.first.toDeterministicMap()['autoConfirmed'],
        isFalse,
      );
    });

    test('8 risks never execute actions', () {
      final engine = LocalMultimodalEngine(clock: clock);
      final analysis = engine.analyzeInput(
        imageInput(text: 'Possível instalação elétrica improvisada e gerador'),
        at: now,
      );
      expect(analysis.risks, isNotEmpty);
      for (final r in analysis.risks) {
        final map = r.toDeterministicMap();
        expect(map['executes'], isFalse);
        expect(map['firesSafeAction'], isFalse);
        expect(map['altersErp'], isFalse);
        expect(r.requiresConfirmation, isTrue);
      }
    });

    test('9 capability canMultimodalIntelligence default false', () {
      expect(const AssistantCapabilities().canMultimodalIntelligence, isFalse);
      expect(
        AssistantCapabilities.localMultimodalIntelligence()
            .canMultimodalIntelligence,
        isFalse,
      );
    });

    test('10 observability counters without sensitive content', () {
      final obs = CollectingMultimodalObservability();
      final facade = LocalMultimodalFacade(
        clock: clock,
        observability: obs,
        canMultimodalIntelligence: true,
      );
      facade.analyze(inputs: [imageInput(text: 'palco sem medidas')]);
      expect(obs.records, isNotEmpty);
      final map = obs.records.last.toDeterministicMap();
      expect(map.containsKey('inputsReceived'), isTrue);
      expect(map.containsKey('analysesGenerated'), isTrue);
      expect(map.containsKey('observationsGenerated'), isTrue);
      expect(map['logsFullContent'], isFalse);
      expect(map['logsBytes'], isFalse);
    });

    test('11 registers five multimodal tools distinct from INT-016', () async {
      final ids = {
        'assistant.multimodalAnalysis',
        'assistant.multimodalSummary',
        'assistant.multimodalObservations',
        'assistant.multimodalRequirements',
        'assistant.multimodalRisks',
      };
      expect(
        LocalMockToolExecutor.catalog.where((t) => ids.contains(t.id.value)),
        hasLength(5),
      );
      expect(
        LocalMockToolExecutor.catalog.where(
          (t) => t.id.value == 'assistant.media',
        ),
        hasLength(1),
      );
      expect(AssistantIntentType.consultativeMultimodalAnalysis, isNotNull);

      final executor = LocalMockToolExecutor(clock: clock);
      final res = await executor.execute(
        const AssistantToolRequest(
          toolId: AssistantToolId('assistant.multimodalAnalysis'),
        ),
      );
      expect(res.result.status, AssistantToolExecutionStatus.succeeded);
      expect(res.result.data['interpretsRealMedia'], 'false');
      expect(res.result.data['distinctFrom'], 'assistant.media');
    });

    test('12 catalog length is 225', () {
      expect(LocalMockToolExecutor.catalog, hasLength(225));
    });

    test('13 pipeline remains read-only', () {
      final facade = LocalMultimodalFacade(
        clock: clock,
        canMultimodalIntelligence: true,
        enrichmentSessionId: 'sess-read-only',
      );
      final handoff = facade.analyze(
        inputs: [
          MultimodalInput(
            id: 'tr-3',
            type: MultimodalInputType.transcript,
            source: MultimodalSource.conversation,
            providedText: 'Cliente pede streaming e LED',
            createdAt: now,
          ),
        ],
      );
      final map = handoff.toDeterministicMap();
      expect(map['writesContext'], isFalse);
      expect(map['writesMemory'], isFalse);
      expect(map['writesWorkflow'], isFalse);
      expect(map['writesTimeline'], isFalse);
      expect(map['createsDraft'], isFalse);
      expect(map['createsRecommendation'], isFalse);
      expect(map['createsInsight'], isFalse);
      expect(map['createsCommercialOpportunity'], isFalse);
      expect(map['firesSafeAction'], isFalse);
      expect(map['interpretsRealMedia'], isFalse);
      expect(handoff.enrichmentSessionId, 'sess-read-only');
    });

    test('14 idempotency for same input', () {
      final engine = LocalMultimodalEngine(clock: clock);
      final input = imageInput(id: 'idem-1', text: 'palco LED');
      final a1 = engine.analyzeInput(input, at: now);
      final a2 = engine.analyzeInput(input, at: now);
      expect(identical(a1, a2) || a1.id == a2.id, isTrue);
      expect(engine.findAnalysis(a1.id), isNotNull);
    });

    test('15 summary and snapshot fields', () {
      final facade = LocalMultimodalFacade(
        clock: clock,
        canMultimodalIntelligence: true,
      );
      final handoff = facade.analyze(
        inputs: [
          imageInput(id: 's1', text: 'acesso estreito'),
          MultimodalInput(
            id: 's2',
            type: MultimodalInputType.transcript,
            source: MultimodalSource.conversation,
            providedText: 'Queremos gerador e LED',
            createdAt: now,
          ),
        ],
      );
      expect(handoff.snapshot, isNotNull);
      final snap = handoff.snapshot!.toDeterministicMap();
      expect(snap.containsKey('inputs'), isTrue);
      expect(snap.containsKey('analyses'), isTrue);
      expect(snap.containsKey('observations'), isTrue);
      expect(snap.containsKey('findings'), isTrue);
      expect(snap.containsKey('requirements'), isTrue);
      expect(snap.containsKey('risks'), isTrue);
      expect(snap['writesContext'], isFalse);
      final summary = handoff.snapshot!.summary.toDeterministicMap();
      expect(summary.containsKey('overallStatus'), isTrue);
      expect(summary.containsKey('totalInputs'), isTrue);
      expect(summary.containsKey('pendingConfirmationCount'), isTrue);
      expect(summary.containsKey('nextSuggestedStep'), isTrue);
      expect(summary['feedsBudgetAutomatically'], isFalse);
      expect(summary['totalInputs'], 2);
    });
  });
}
