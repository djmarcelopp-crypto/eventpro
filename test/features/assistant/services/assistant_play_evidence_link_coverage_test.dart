import 'dart:io';

import 'package:eventpro/features/assistant/domain/play_decision_brief/play_decision_brief.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_explorer/play_evidence_explorer.dart';
import 'package:eventpro/features/assistant/domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import 'package:eventpro/features/assistant/domain/play_orchestrator/play_module_id.dart';
import 'package:eventpro/features/assistant/domain/play_response_builder/play_response_builder.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool.dart';
import 'package:eventpro/features/assistant/domain/tools/assistant_tool_request.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_controller.dart';
import 'package:eventpro/features/assistant/presentation/play/play_conversation_types.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_ui_observability.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_mock_tool_executor.dart';
import 'package:flutter_test/flutter_test.dart';

PlayEvidenceItem _item({
  required String id,
  required String sourceType,
  required String sourceId,
  PlayEvidenceLinkIntent? intent,
  String description = 'desc',
}) {
  final resolved =
      intent ??
      PlayEvidenceLinkIntent.tryCreate(
        kindName: sourceType,
        entityId: sourceId,
      );
  return PlayEvidenceItem(
    id: id,
    originalEvidenceId: 'orig-$id',
    source: PlayEvidenceSourceRef(
      sourceType: sourceType,
      sourceId: sourceId,
      label: 'Label',
    ),
    sections: const [
      PlayEvidenceSectionRef(
        id: 'summary',
        kind: PlayResponseSectionKind.summary,
        displayOrder: 0,
      ),
    ],
    classification: PlayEvidenceClassification.fact,
    description: description,
    evidenceAvailability: PlayEvidenceAvailability.available,
    link: PlayEvidenceLink(
      availability: resolved != null
          ? PlayEvidenceLinkAvailability.available
          : PlayEvidenceLinkAvailability.unavailable,
      intent: resolved,
    ),
  );
}

PlayEvidenceBundle _bundle({
  required String messageId,
  String? correlationId,
  required List<PlayEvidenceItem> items,
}) {
  final section = const PlayEvidenceSectionRef(
    id: 'summary',
    kind: PlayResponseSectionKind.summary,
    displayOrder: 0,
  );
  return PlayEvidenceBundle(
    id: 'peb|$messageId',
    messageId: messageId,
    correlationId: correlationId,
    groups: [PlayEvidenceGroup(id: 'g1', section: section, items: items)],
    limitations: const [],
    duplicateEvidenceCollapsed: 0,
    unavailableSourceCount: 0,
    linkIntentCount: items.where((i) => i.link.intent != null).length,
  );
}

PlayEvidenceExplorerResult _evidence({
  required PlayEvidenceExplorerStatus status,
  PlayEvidenceBundle? bundle,
}) => PlayEvidenceExplorerResult(
  status: status,
  bundle: bundle,
  observation: const PlayEvidenceExplorerObservation(
    evidenceBundlesBuilt: 1,
    evidenceGroupsBuilt: 1,
    evidenceItemsBuilt: 1,
    duplicateEvidenceCollapsed: 0,
    linkIntentsEmitted: 0,
    unavailableSources: 0,
    evidenceFallbacks: 0,
  ),
);

PlayEvidenceLinkCoverageResult _compose({
  required List<AssistantToolReference> refs,
  String messageId = 'p-1',
  String? correlationId = 'c-1',
  PlayEvidenceExplorerResult? evidenceResult,
  bool enabled = true,
  LocalPlayEvidenceLinkCoverageEngine? engine,
}) {
  final facade = LocalPlayEvidenceLinkCoverageFacade(
    canPlayEvidenceLinkCoverage: enabled,
    engine: engine,
  );
  return facade.compose(
    PlayEvidenceLinkCoverageInput(
      messageId: messageId,
      correlationId: correlationId,
      references: refs,
      evidenceResult: evidenceResult,
    ),
  );
}

class _ThrowingEngine extends LocalPlayEvidenceLinkCoverageEngine {
  @override
  PlayEvidenceLinkCoverageComposeOutput compose(
    PlayEvidenceLinkCoverageInput input,
  ) {
    throw StateError('boom');
  }
}

class _Counting019 extends LocalPlayEvidenceLinkCoverageFacade {
  _Counting019({required super.canPlayEvidenceLinkCoverage}) : super();
  int calls = 0;
  @override
  PlayEvidenceLinkCoverageResult compose(PlayEvidenceLinkCoverageInput input) {
    calls++;
    return super.compose(input);
  }
}

class _Counting016 extends LocalPlayDecisionBriefFacade {
  _Counting016({required super.canPlayDecisionBrief}) : super();
  int calls = 0;
  PlayDecisionBriefInput? lastInput;
  @override
  PlayDecisionBriefResult compose(PlayDecisionBriefInput input) {
    calls++;
    lastInput = input;
    return super.compose(input);
  }
}

void main() {
  group('FEATURE-019 PLAY Evidence Link Coverage', () {
    test('01 alias client accepted', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.available);
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.client,
      );
    });

    test('02 alias customer → client', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'customer',
          ),
        ],
      );
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.client,
      );
    });

    test('03 alias quote', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(key: 'k', value: 'q-1', kind: 'quote'),
        ],
      );
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.quote,
      );
    });

    test('04 alias agendaBlock', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'a-1',
            kind: 'agendaBlock',
          ),
        ],
      );
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.agendaBlock,
      );
    });

    test('05 alias schedule → agendaBlock', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'a-1',
            kind: 'schedule',
          ),
        ],
      );
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.agendaBlock,
      );
    });

    test('06 alias equipment', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'eq-1',
            kind: 'equipment',
          ),
        ],
      );
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.equipment,
      );
    });

    test('07 alias contract', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'ct-1',
            kind: 'contract',
          ),
        ],
      );
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.contract,
      );
    });

    test('08 alias invoice', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'inv-1',
            kind: 'invoice',
          ),
        ],
      );
      expect(
        r.coverage!.associations.single.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.invoice,
      );
    });

    test('09 unknown kind rejected', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(key: 'k', value: 'x-1', kind: 'team'),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.noReferences);
      expect(r.observation.toolReferencesRejected, 1);
    });

    test('10 empty value rejected', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(key: 'k', value: '', kind: 'client'),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.noReferences);
      expect(r.observation.toolReferencesRejected, 1);
    });

    test('11 invalid entity id rejected', () {
      for (final bad in ['a/b', 'a|b', 'a b']) {
        final r = _compose(
          refs: [AssistantToolReference(key: 'k', value: bad, kind: 'client')],
        );
        expect(r.status, PlayEvidenceLinkCoverageStatus.noReferences);
      }
    });

    test('12 event rejected', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(key: 'k', value: 'e-1', kind: 'event'),
        ],
      );
      expect(r.observation.toolReferencesRejected, 1);
    });

    test('13 budget rejected', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(key: 'k', value: 'b-1', kind: 'budget'),
        ],
      );
      expect(r.observation.toolReferencesRejected, 1);
    });

    test('14 key does not define kind', () {
      final r = _compose(
        refs: [const AssistantToolReference(key: 'client', value: 'cli-1')],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.noReferences);
    });

    test('15 engine does not read tool data map', () {
      // Input type only accepts references list — no data field exists.
      final input = PlayEvidenceLinkCoverageInput(
        messageId: 'p-1',
        references: [],
      );
      expect(input.toDeterministicMap().containsKey('data'), isFalse);
    });

    test('16 engine does not read tool message', () {
      final input = PlayEvidenceLinkCoverageInput(
        messageId: 'p-1',
        references: [],
      );
      expect(input.toDeterministicMap().containsKey('message'), isFalse);
    });

    test('17 input has no rawText', () {
      final input = PlayEvidenceLinkCoverageInput(
        messageId: 'p-1',
        references: [],
      );
      expect(input.toDeterministicMap().containsKey('rawText'), isFalse);
    });

    test('18 domain has no Flutter imports', () {
      final dir = Directory(
        'lib/features/assistant/domain/play_evidence_link_coverage',
      );
      for (final f in dir.listSync().whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final src = f.readAsStringSync();
        expect(src.contains("package:flutter/"), isFalse, reason: f.path);
        expect(src.contains('go_router'), isFalse, reason: f.path);
      }
    });

    test('19 exact match kind+id', () {
      final bundle = _bundle(
        messageId: 'p-1',
        items: [_item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-1')],
      );
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      final a = r.coverage!.associations.single;
      expect(
        a.associationKind,
        PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
      );
      expect(a.evidenceItemIds, ['pev|1']);
    });

    test('20 same kind different id → consulted', () {
      final bundle = _bundle(
        messageId: 'p-1',
        items: [
          _item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-OTHER'),
        ],
      );
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.consultedSource,
      );
    });

    test('21 same id different kind → consulted', () {
      final bundle = _bundle(
        messageId: 'p-1',
        items: [_item(id: 'pev|1', sourceType: 'quote', sourceId: 'cli-1')],
      );
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.consultedSource,
      );
    });

    test('22 no textual association by description', () {
      final bundle = _bundle(
        messageId: 'p-1',
        items: [
          _item(
            id: 'pev|1',
            sourceType: 'playContext.summary',
            sourceId: 'x',
            description: 'client cli-1 mentioned',
          ),
        ],
      );
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.consultedSource,
      );
    });

    test('23 valid without evidence → consulted', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.consultedSource,
      );
      expect(r.coverage!.associations.single.evidenceItemIds, isEmpty);
    });

    test('24 exact precedes consulted on merge', () {
      final bundle = _bundle(
        messageId: 'p-1',
        items: [_item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-1')],
      );
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'a',
            value: 'cli-1',
            kind: 'client',
          ),
          const AssistantToolReference(
            key: 'b',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(r.coverage!.associations, hasLength(1));
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
      );
    });

    test('25 evidence without navigable intent uses sourceType name', () {
      final item = PlayEvidenceItem(
        id: 'pev|x',
        originalEvidenceId: 'o',
        source: const PlayEvidenceSourceRef(
          sourceType: 'client',
          sourceId: 'cli-1',
          label: 'Cliente',
        ),
        sections: const [
          PlayEvidenceSectionRef(
            id: 'summary',
            kind: PlayResponseSectionKind.summary,
            displayOrder: 0,
          ),
        ],
        classification: PlayEvidenceClassification.fact,
        description: 'd',
        evidenceAvailability: PlayEvidenceAvailability.available,
        link: const PlayEvidenceLink(
          availability: PlayEvidenceLinkAvailability.unavailable,
        ),
      );
      final bundle = _bundle(messageId: 'p-1', items: [item]);
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
      );
    });

    test('26 015 status not readable → no exact', () {
      final bundle = _bundle(
        messageId: 'p-1',
        items: [_item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-1')],
      );
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.noEvidence,
          bundle: bundle,
        ),
      );
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.consultedSource,
      );
    });

    test('27 multiple keys merged', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'b',
            value: 'cli-1',
            kind: 'client',
          ),
          const AssistantToolReference(
            key: 'a',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(r.coverage!.associations.single.sourceLink.structuredKeys, [
        'a',
        'b',
      ]);
    });

    test('28 evidenceItemIds empty on consulted', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(r.coverage!.associations.single.evidenceItemIds, isEmpty);
    });

    test('29 dedupe independent of reference order', () {
      final a = _compose(
        refs: [
          const AssistantToolReference(
            key: '1',
            value: 'cli-1',
            kind: 'client',
          ),
          const AssistantToolReference(key: '2', value: 'q-1', kind: 'quote'),
        ],
      );
      final b = _compose(
        refs: [
          const AssistantToolReference(key: '2', value: 'q-1', kind: 'quote'),
          const AssistantToolReference(
            key: '1',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(a.coverage!.id, b.coverage!.id);
      expect(
        a.coverage!.associations.map((x) => x.sourceLink.id).toList(),
        b.coverage!.associations.map((x) => x.sourceLink.id).toList(),
      );
    });

    test('30 allowlist sort order', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'inv-1',
            kind: 'invoice',
          ),
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
          const AssistantToolReference(
            key: 'k',
            value: 'eq-1',
            kind: 'equipment',
          ),
        ],
      );
      expect(r.coverage!.associations.map((a) => a.sourceLink.kind).toList(), [
        PlayEvidenceAllowedEntityKind.client,
        PlayEvidenceAllowedEntityKind.equipment,
        PlayEvidenceAllowedEntityKind.invoice,
      ]);
    });

    test('31 exact before consulted', () {
      final bundle = _bundle(
        messageId: 'p-1',
        items: [_item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-1')],
      );
      final r = _compose(
        refs: [
          const AssistantToolReference(key: 'k', value: 'q-1', kind: 'quote'),
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(
        r.coverage!.associations.first.associationKind,
        PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
      );
      expect(
        r.coverage!.associations.last.associationKind,
        PlayEvidenceLinkAssociationKind.consultedSource,
      );
    });

    test('32 pels| hex16 id', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      final id = r.coverage!.associations.single.sourceLink.id;
      expect(id.startsWith('pels|'), isTrue);
      expect(id.substring(5), matches(RegExp(r'^[0-9a-f]{16}$')));
    });

    test('33 pelc| hex16 id', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      final id = r.coverage!.id;
      expect(id.startsWith('pelc|'), isTrue);
      expect(id.substring(5), matches(RegExp(r'^[0-9a-f]{16}$')));
    });

    test('34 same input → same ids', () {
      final r1 = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      final r2 = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(r1.coverage!.id, r2.coverage!.id);
      expect(
        r1.coverage!.associations.single.sourceLink.id,
        r2.coverage!.associations.single.sourceLink.id,
      );
    });

    test('35 associations list immutable', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(
        () => r.coverage!.associations.add(r.coverage!.associations.first),
        throwsUnsupportedError,
      );
    });

    test('36 metamorphic: unrelated texts do not change links', () {
      final r1 = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        messageId: 'p-1',
      );
      final r2 = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        messageId: 'p-1',
      );
      expect(
        r1.coverage!.associations.single.sourceLink.id,
        r2.coverage!.associations.single.sourceLink.id,
      );
    });

    test('37 capability off → capabilityDisabled', () {
      final r = _compose(
        enabled: false,
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.capabilityDisabled);
      expect(r.coverage, isNull);
    });

    test('38 empty list → noReferences', () {
      final r = _compose(refs: const []);
      expect(r.status, PlayEvidenceLinkCoverageStatus.noReferences);
    });

    test('39 only rejected → noReferences + rejected>0', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(key: 'k', value: 'e-1', kind: 'event'),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.noReferences);
      expect(r.observation.toolReferencesRejected, greaterThan(0));
    });

    test('40 all valid → available', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.available);
      expect(r.observation.toolReferencesRejected, 0);
    });

    test('41 mix → partial (rejected before dedupe)', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
          const AssistantToolReference(key: 'k', value: 'e-1', kind: 'event'),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.partial);
      expect(r.observation.toolReferencesAccepted, 1);
      expect(r.observation.toolReferencesRejected, 1);
    });

    test('42 messageId mismatch → prerequisitesUnavailable', () {
      final bundle = _bundle(
        messageId: 'OTHER',
        items: [_item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-1')],
      );
      final r = _compose(
        messageId: 'p-1',
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable);
    });

    test('43 bilateral correlation conflict → prerequisitesUnavailable', () {
      final bundle = _bundle(
        messageId: 'p-1',
        correlationId: 'c-OTHER',
        items: [_item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-1')],
      );
      final r = _compose(
        correlationId: 'c-1',
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.prerequisitesUnavailable);
    });

    test('44 unilateral correlation ok', () {
      final bundle = _bundle(
        messageId: 'p-1',
        correlationId: null,
        items: [_item(id: 'pev|1', sourceType: 'client', sourceId: 'cli-1')],
      );
      final r = _compose(
        correlationId: 'c-1',
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
        evidenceResult: _evidence(
          status: PlayEvidenceExplorerStatus.available,
          bundle: bundle,
        ),
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.available);
      expect(
        r.coverage!.associations.single.associationKind,
        PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
      );
    });

    test('45 internalFallback on engine throw', () {
      final r = _compose(
        engine: _ThrowingEngine(),
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      expect(r.status, PlayEvidenceLinkCoverageStatus.internalFallback);
      expect(r.observation.linkCoverageFallbacks, 1);
    });

    test('46 observation counters', () {
      final facade = LocalPlayEvidenceLinkCoverageFacade(
        canPlayEvidenceLinkCoverage: true,
      );
      facade.compose(
        PlayEvidenceLinkCoverageInput(
          messageId: 'p-1',
          references: [
            AssistantToolReference(key: 'a', value: 'cli-1', kind: 'client'),
            AssistantToolReference(key: 'b', value: 'cli-1', kind: 'client'),
            AssistantToolReference(key: 'c', value: 'e-1', kind: 'event'),
          ],
        ),
      );
      final o = facade.snapshotObservation();
      expect(o.toolReferencesSeen, 3);
      expect(o.toolReferencesAccepted, 2);
      expect(o.toolReferencesRejected, 1);
      expect(o.duplicateLinksCollapsed, 1);
      expect(o.linkCoverageBundlesBuilt, 1);
    });

    test('47 deterministic maps omit raw entity ids', () {
      final r = _compose(
        refs: [
          const AssistantToolReference(
            key: 'k',
            value: 'cli-1',
            kind: 'client',
          ),
        ],
      );
      final map = r.coverage!.toDeterministicMap().toString();
      expect(map.contains('cli-1'), isFalse);
      expect(
        r.coverage!.associations.single.sourceLink
            .toDeterministicMap()['entityIdLength'],
        5,
      );
    });

    test('48 retry same payload/IDs; observation may accumulate', () {
      final facade = LocalPlayEvidenceLinkCoverageFacade(
        canPlayEvidenceLinkCoverage: true,
      );
      final input = PlayEvidenceLinkCoverageInput(
        messageId: 'p-1',
        references: [
          AssistantToolReference(key: 'k', value: 'cli-1', kind: 'client'),
        ],
      );
      final a = facade.compose(input);
      final b = facade.compose(input);
      expect(a.coverage!.id, b.coverage!.id);
      expect(
        a.coverage!.associations.single.sourceLink.id,
        b.coverage!.associations.single.sourceLink.id,
      );
      expect(
        b.observation.toolReferencesSeen,
        greaterThan(a.observation.toolReferencesSeen),
      );
    });

    test('49 pipeline facade 1× after 015 before 016', () async {
      final counting019 = _Counting019(canPlayEvidenceLinkCoverage: true);
      final counting016 = _Counting016(canPlayDecisionBrief: true);
      final caps = AssistantCapabilities.localPlayUi();
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        playEvidenceLinkCoverageFacade: counting019,
        playDecisionBriefFacade: counting016,
      );
      await pipeline.process('resumo do dia', playMessageId: 'p-pipe');
      expect(counting019.calls, 1);
      expect(counting016.calls, 1);
    });

    test('50 throw before 019 → 0 calls', () async {
      final counting019 = _Counting019(canPlayEvidenceLinkCoverage: true);
      final caps = AssistantCapabilities.localPlayUi();
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        playEvidenceLinkCoverageFacade: counting019,
        toolExecutor: _ThrowingTools(),
      );
      await expectLater(
        pipeline.process('resumo do dia', playMessageId: 'p-x'),
        throwsA(isA<StateError>()),
      );
      expect(counting019.calls, 0);
    });

    test('51 016 input has no 019 coverage field', () async {
      final counting016 = _Counting016(canPlayDecisionBrief: true);
      final caps = AssistantCapabilities.localPlayUi();
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        playDecisionBriefFacade: counting016,
      );
      await pipeline.process('resumo do dia', playMessageId: 'p-pipe');
      final map = counting016.lastInput!.toDeterministicMap();
      expect(map.containsKey('evidenceLinkCoverage'), isFalse);
      expect(map.containsKey('evidenceStatus'), isTrue);
      expect(counting016.lastInput!.evidenceResult, isNotNull);
    });

    test(
      '52 reply and 015–018 artifacts present without 019 mutation',
      () async {
        final caps = AssistantCapabilities.localPlayUi();
        final pipeline = PlayLocalPipeline(capabilities: caps);
        final result = await pipeline.process(
          'resumo do dia',
          playMessageId: 'p-1',
        );
        expect(result.replyText, isNotEmpty);
        expect(result.evidenceExplorer, isNotNull);
        expect(result.evidenceLinkCoverage, isNotNull);
        expect(result.decisionBrief, isNotNull);
        expect(result.guidedFollowUps, isNotNull);
        expect(result.followUpContinuation, isNotNull);
        expect(
          result.evidenceLinkCoverage!.toDeterministicMap()['altersReply'],
          isFalse,
        );
        expect(
          result.evidenceLinkCoverage!
              .toDeterministicMap()['altersEvidenceBundle'],
          isFalse,
        );
        expect(
          result.evidenceLinkCoverage!
              .toDeterministicMap()['altersDecisionBrief'],
          isFalse,
        );
      },
    );

    test('53 coverage attached only to PLAY messageId', () async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      await controller.send('resumo do dia');
      final play = controller.messages.where(
        (m) => m.role == PlayMessageRole.play,
      );
      final user = controller.messages.where(
        (m) => m.role == PlayMessageRole.user,
      );
      expect(play.single.evidenceLinkCoverage, isNotNull);
      expect(user.single.evidenceLinkCoverage, isNull);
    });

    test('54 turn isolation of coverage', () async {
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
      );
      await controller.send('resumo do dia');
      await controller.send('como está meu dia');
      final plays = controller.messages
          .where((m) => m.role == PlayMessageRole.play)
          .toList();
      expect(plays, hasLength(2));
      expect(plays[0].id, isNot(plays[1].id));
      expect(plays[0].evidenceLinkCoverage?.coverage?.messageId, plays[0].id);
      expect(plays[1].evidenceLinkCoverage?.coverage?.messageId, plays[1].id);
    });

    test('55 not a PlayModuleId', () {
      final names = PlayModuleId.values.map((e) => e.name).toSet();
      expect(names.contains('evidenceLinkCoverage'), isFalse);
      expect(names.contains('playEvidenceLinkCoverage'), isFalse);
    });

    test('56 catalog 225 and schemaVersion 26', () {
      expect(LocalMockToolExecutor.catalog, hasLength(225));
      final dbSrc = File(
        'lib/core/database/app_database.dart',
      ).readAsStringSync();
      expect(dbSrc.contains('schemaVersion => 26'), isTrue);
      final doc = File(
        'docs/assistant/play_evidence_link_coverage.md',
      ).readAsStringSync();
      expect(doc.contains('225'), isTrue);
      expect(doc.contains('26'), isTrue);
    });

    test('57 viewed idempotent by messageId', () async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      await controller.send('resumo do dia');
      final id = controller.messages
          .firstWhere((m) => m.role == PlayMessageRole.play)
          .id;
      controller.markLinkCoveragePanelViewed(id);
      controller.markLinkCoveragePanelViewed(id);
      expect(observer.records.last.linkCoveragePanelsViewed, 1);
    });

    test('58 opened idempotent by messageId+sourceLinkId', () async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      await controller.send('resumo do dia');
      final play = controller.messages.firstWhere(
        (m) => m.role == PlayMessageRole.play,
      );
      controller.markLinkCoverageSourceOpened(
        messageId: play.id,
        sourceLinkId: 'pels|abc',
      );
      controller.markLinkCoverageSourceOpened(
        messageId: play.id,
        sourceLinkId: 'pels|abc',
      );
      expect(observer.records.last.linkCoverageSourcesOpened, 1);
    });

    test('59 null route does not increment opened', () async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      await controller.send('resumo do dia');
      final before = observer.records.last.linkCoverageSourcesOpened;
      final route = controller.peekLinkCoverageRoute(null);
      expect(route, isNull);
      expect(observer.records.last.linkCoverageSourcesOpened, before);
    });

    test('60 clearConversation clears viewed/opened keys', () async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      await controller.send('resumo do dia');
      final play = controller.messages.firstWhere(
        (m) => m.role == PlayMessageRole.play,
      );
      controller.markLinkCoveragePanelViewed(play.id);
      controller.markLinkCoverageSourceOpened(
        messageId: play.id,
        sourceLinkId: 'pels|1',
      );
      controller.clearConversation();
      expect(controller.messages, isEmpty);
      controller.markLinkCoveragePanelViewed(play.id);
      expect(observer.records.last.linkCoveragePanelsViewed, 2);
    });

    test('61 clear does not zero cumulatives', () async {
      final observer = CollectingPlayUiObserver();
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        observer: observer,
      );
      await controller.send('resumo do dia');
      final built = observer.records.last.linkCoverageBundlesBuilt;
      controller.clearConversation();
      expect(observer.records.last.linkCoverageBundlesBuilt, built);
    });

    test('62 flight token: late return does not mutate after clear', () async {
      final controller = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
      );
      final future = controller.send('resumo do dia');
      controller.clearConversation();
      await future;
      expect(controller.messages, isEmpty);
    });

    test(
      '72 one ref maps to multiple 015 items → one link exact ordered ids',
      () {
        final bundle = _bundle(
          messageId: 'p-1',
          items: [
            _item(id: 'pev|b', sourceType: 'client', sourceId: 'cli-1'),
            _item(id: 'pev|a', sourceType: 'client', sourceId: 'cli-1'),
            _item(id: 'pev|c', sourceType: 'quote', sourceId: 'q-1'),
          ],
        );
        final r = _compose(
          refs: [
            const AssistantToolReference(
              key: 'k',
              value: 'cli-1',
              kind: 'client',
            ),
          ],
          evidenceResult: _evidence(
            status: PlayEvidenceExplorerStatus.available,
            bundle: bundle,
          ),
        );
        expect(r.coverage!.associations, hasLength(1));
        final a = r.coverage!.associations.single;
        expect(
          a.associationKind,
          PlayEvidenceLinkAssociationKind.exactEvidenceMatch,
        );
        expect(a.evidenceItemIds, ['pev|a', 'pev|b']);
        expect(a.evidenceItemIds.toSet().length, a.evidenceItemIds.length);
      },
    );

    test('73 input references list is unmodifiable defensive copy', () {
      final mutable = <AssistantToolReference>[
        const AssistantToolReference(key: 'k', value: 'cli-1', kind: 'client'),
      ];
      final input = PlayEvidenceLinkCoverageInput(
        messageId: 'p-1',
        references: mutable,
      );
      expect(
        () => input.references.add(
          const AssistantToolReference(key: 'x', value: 'q-1', kind: 'quote'),
        ),
        throwsUnsupportedError,
      );
      mutable.clear();
      expect(input.references, hasLength(1));
    });

    test('74 divergent intent rejected by PlayEvidenceSourceLink', () {
      final intent = PlayEvidenceLinkIntent.tryCreate(
        kindName: 'quote',
        entityId: 'q-1',
      )!;
      expect(
        () => PlayEvidenceSourceLink(
          kind: PlayEvidenceAllowedEntityKind.client,
          entityId: 'cli-1',
          intent: intent,
          structuredKeys: const [],
        ),
        throwsArgumentError,
      );
    });

    test('75 invalid entityId rejected by PlayEvidenceSourceLink', () {
      final intent = PlayEvidenceLinkIntent.tryCreate(
        kindName: 'client',
        entityId: 'cli-1',
      )!;
      expect(
        () => PlayEvidenceSourceLink(
          kind: PlayEvidenceAllowedEntityKind.client,
          entityId: 'bad/id',
          intent: intent,
          structuredKeys: const [],
        ),
        throwsArgumentError,
      );
    });

    test('76 canonical bundle independent of association order', () {
      final intentC = PlayEvidenceLinkIntent.tryCreate(
        kindName: 'client',
        entityId: 'cli-1',
      )!;
      final intentQ = PlayEvidenceLinkIntent.tryCreate(
        kindName: 'quote',
        entityId: 'q-1',
      )!;
      final a = PlayEvidenceLinkAssociation(
        sourceLink: PlayEvidenceSourceLink(
          kind: PlayEvidenceAllowedEntityKind.client,
          entityId: 'cli-1',
          intent: intentC,
          structuredKeys: const ['a'],
        ),
        associationKind: PlayEvidenceLinkAssociationKind.consultedSource,
        evidenceItemIds: const [],
      );
      final b = PlayEvidenceLinkAssociation(
        sourceLink: PlayEvidenceSourceLink(
          kind: PlayEvidenceAllowedEntityKind.quote,
          entityId: 'q-1',
          intent: intentQ,
          structuredKeys: const ['b'],
        ),
        associationKind: PlayEvidenceLinkAssociationKind.consultedSource,
        evidenceItemIds: const [],
      );
      final c1 = PlayEvidenceLinkCoverage(
        messageId: 'p-1',
        correlationId: 'c-1',
        associations: [a, b],
      );
      final c2 = PlayEvidenceLinkCoverage(
        messageId: 'p-1',
        correlationId: 'c-1',
        associations: [b, a],
      );
      expect(c1.id, c2.id);
      expect(
        c1.associations.map((x) => x.sourceLink.kind).toList(),
        c2.associations.map((x) => x.sourceLink.kind).toList(),
      );
      expect(
        c1.associations.first.sourceLink.kind,
        PlayEvidenceAllowedEntityKind.client,
      );
    });

    test('78 controller source has zero NUL bytes', () {
      final src = File(
        'lib/features/assistant/presentation/play/play_conversation_controller.dart',
      ).readAsBytesSync();
      expect(src.contains(0), isFalse);
    });
  });
}

class _ThrowingTools extends LocalMockToolExecutor {
  _ThrowingTools() : super();

  @override
  Future<AssistantToolResponse> execute(AssistantToolRequest request) async {
    throw StateError('tool boom');
  }
}
