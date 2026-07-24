import '../play_response_builder/play_response_blueprint.dart';
import '../play_response_builder/play_response_section_kind.dart';
import 'play_evidence_availability.dart';
import 'play_evidence_bundle.dart';
import 'play_evidence_classification.dart';
import 'play_evidence_group.dart';
import 'play_evidence_item.dart';
import 'play_evidence_limitation.dart';
import 'play_evidence_link_intent.dart';
import 'play_evidence_section_ref.dart';
import 'play_evidence_source_ref.dart';
import 'play_evidence_stable_digest.dart';

/// FEATURE-015 — deterministic evidence extraction from a FEATURE-014 blueprint.
///
/// Pure Dart — no Flutter / router / presentation imports.
class LocalPlayEvidenceExplorerEngine {
  const LocalPlayEvidenceExplorerEngine();

  PlayEvidenceBundle explore({
    required PlayResponseBlueprint blueprint,
    required String messageId,
    String? correlationId,
  }) {
    final collapsed = <int>[0];
    final byId = <String, _Acc>{};
    final limitations = <PlayEvidenceLimitation>[];

    // 1) Materialize limitations exclusively from blueprint.limitations.
    final limSection = PlayEvidenceSectionRef(
      id: 'limitations',
      kind: PlayResponseSectionKind.limitations,
      displayOrder: PlayResponseSectionKind.limitations.displayOrder,
    );
    for (final lim in blueprint.limitations) {
      final typed = PlayEvidenceLimitation.fromResponse(lim);
      limitations.add(typed);
      _accumulate(
        byId,
        collapsed,
        originalEvidenceId: typed.id,
        sourceType: 'limitation',
        sourceId: typed.code,
        label: 'Limitação',
        description: typed.message,
        section: limSection,
        classification: PlayEvidenceClassification.limitation,
        classifying: true,
        known: true,
      );
    }

    // 2) Walk sections in blueprint order. Skip limitations section content
    //    (canonical source is blueprint.limitations). Evidence is classification-
    //    neutral and never promotes/overrides existing classification/availability.
    for (final section in blueprint.sections) {
      if (section.kind == PlayResponseSectionKind.limitations) continue;
      final sectionRef = PlayEvidenceSectionRef(
        id: section.id,
        kind: section.kind,
        displayOrder: section.kind.displayOrder,
      );
      final classification = _classificationForSection(section.kind);
      final classifying = classification != null;
      for (final item in section.items) {
        if (item.evidenceRefs.isEmpty) {
          if (_isFactualSection(section.kind) || !classifying) {
            // Neutral evidence-only items without refs: materialize unavailable
            // when no classifying section; factual sections materialize as fact.
            if (classifying ||
                section.kind == PlayResponseSectionKind.evidence) {
              _accumulate(
                byId,
                collapsed,
                originalEvidenceId: item.id,
                sourceType: item.originType,
                sourceId: item.originId,
                label: _labelForSource(item.originType),
                description: item.content,
                section: sectionRef,
                classification:
                    classification ?? PlayEvidenceClassification.unclassified,
                classifying: classifying,
                known: classifying,
              );
            }
          }
          continue;
        }
        for (final ref in item.evidenceRefs) {
          _accumulate(
            byId,
            collapsed,
            originalEvidenceId: ref.id,
            sourceType: ref.sourceType,
            sourceId: ref.sourceId,
            label: _labelForSource(ref.sourceType),
            description: ref.claim,
            section: sectionRef,
            classification:
                classification ?? PlayEvidenceClassification.unclassified,
            classifying: classifying,
            known: classifying,
          );
        }
      }
    }

    final items = byId.values.map((a) => a.toItem()).toList()
      ..sort(_compareItems);
    final groups = _group(items);
    final unavailable = items
        .where(
          (i) => i.evidenceAvailability == PlayEvidenceAvailability.unavailable,
        )
        .length;
    final links = items.where((i) => i.link.intent != null).length;
    final bundleId =
        'peb|${playEvidenceStableDigest('bundle|$messageId|${blueprint.id}|${items.map((i) => i.id).join(',')}')}';

    return PlayEvidenceBundle(
      id: bundleId,
      messageId: messageId,
      correlationId: correlationId,
      groups: groups,
      limitations: limitations,
      duplicateEvidenceCollapsed: collapsed[0],
      unavailableSourceCount: unavailable,
      linkIntentCount: links,
    );
  }

  /// Returns null for classification-neutral sections (e.g. evidence).
  PlayEvidenceClassification? _classificationForSection(
    PlayResponseSectionKind kind,
  ) {
    return switch (kind) {
      PlayResponseSectionKind.crossModuleInsights =>
        PlayEvidenceClassification.correlation,
      PlayResponseSectionKind.timeline ||
      PlayResponseSectionKind.summary ||
      PlayResponseSectionKind.highlights => PlayEvidenceClassification.fact,
      PlayResponseSectionKind.evidence => null,
      PlayResponseSectionKind.limitations =>
        PlayEvidenceClassification.limitation,
    };
  }

  bool _isFactualSection(PlayResponseSectionKind kind) =>
      kind == PlayResponseSectionKind.summary ||
      kind == PlayResponseSectionKind.highlights ||
      kind == PlayResponseSectionKind.timeline;

  void _accumulate(
    Map<String, _Acc> byId,
    List<int> collapsed, {
    required String originalEvidenceId,
    required String sourceType,
    required String sourceId,
    required String label,
    required String description,
    required PlayEvidenceSectionRef section,
    required PlayEvidenceClassification classification,
    required bool classifying,
    required bool known,
  }) {
    final desc = description.trim();
    final id = PlayEvidenceItem.stableId(
      sourceType: sourceType,
      sourceId: sourceId,
      originalEvidenceId: originalEvidenceId,
      description: desc.isEmpty ? originalEvidenceId : desc,
    );
    final existing = byId[id];
    if (existing != null) {
      collapsed[0]++;
      existing.addSection(section);
      // Neutral (evidence / unclassified) merges never change availability.
      if (!classifying) return;
      // Deterministic precedence — independent of section walk order.
      if (classification.precedenceRank >
          existing.classification.precedenceRank) {
        existing.classification = classification;
      }
      if (known && desc.isNotEmpty) {
        existing.known = true;
      }
      existing.hasClassifyingSection = true;
      return;
    }
    byId[id] = _Acc(
      id: id,
      originalEvidenceId: originalEvidenceId,
      sourceType: sourceType,
      sourceId: sourceId,
      label: label,
      description: desc.isEmpty ? label : desc,
      sections: [section],
      classification: classification,
      hasClassifyingSection: classifying,
      known: classifying && known && desc.isNotEmpty,
    );
  }

  List<PlayEvidenceGroup> _group(List<PlayEvidenceItem> items) {
    final order = <String>[];
    final map = <String, List<PlayEvidenceItem>>{};
    final refs = <String, PlayEvidenceSectionRef>{};
    for (final item in items) {
      // Place item in every linked real section group.
      final targets = item.sections.isEmpty
          ? <PlayEvidenceSectionRef>[]
          : item.sections;
      for (final section in targets) {
        final sid = section.id;
        if (!map.containsKey(sid)) {
          order.add(sid);
          map[sid] = [];
          refs[sid] = section;
        }
        map[sid]!.add(item);
      }
    }
    order.sort((a, b) {
      final byOrder = refs[a]!.displayOrder.compareTo(refs[b]!.displayOrder);
      if (byOrder != 0) return byOrder;
      return a.compareTo(b);
    });
    return [
      for (final sid in order)
        PlayEvidenceGroup(
          id: 'peg|${playEvidenceStableDigest('group|$sid|${refs[sid]!.kind.name}')}',
          section: refs[sid]!,
          items: map[sid]!,
        ),
    ];
  }

  String _labelForSource(String sourceType) {
    if (sourceType.startsWith('playContext')) return 'Contexto da sessão';
    return switch (sourceType) {
      'executiveTimeline' => 'Linha do tempo',
      'crossModuleInsights' => 'Insight entre módulos',
      'limitation' => 'Limitação',
      'lifecycle' => 'Lifecycle',
      'preparation' => 'Preparation',
      'daily' => 'Daily Operations',
      'brain' => 'Event Brain',
      'proposal' => 'Proposal',
      'commercial' => 'Commercial',
      _ => sourceType,
    };
  }

  int _compareItems(PlayEvidenceItem a, PlayEvidenceItem b) {
    final oa = a.sections.isEmpty ? 999 : a.sections.first.displayOrder;
    final ob = b.sections.isEmpty ? 999 : b.sections.first.displayOrder;
    final byOrder = oa.compareTo(ob);
    if (byOrder != 0) return byOrder;
    final sa = a.sections.isEmpty ? '' : a.sections.first.id;
    final sb = b.sections.isEmpty ? '' : b.sections.first.id;
    final bySection = sa.compareTo(sb);
    if (bySection != 0) return bySection;
    final byClass = a.classification.sortRank.compareTo(
      b.classification.sortRank,
    );
    if (byClass != 0) return byClass;
    final byType = a.source.sourceType.compareTo(b.source.sourceType);
    if (byType != 0) return byType;
    return a.id.compareTo(b.id);
  }
}

class _Acc {
  _Acc({
    required this.id,
    required this.originalEvidenceId,
    required this.sourceType,
    required this.sourceId,
    required this.label,
    required this.description,
    required List<PlayEvidenceSectionRef> sections,
    required this.classification,
    required this.hasClassifyingSection,
    required this.known,
  }) : sections = List<PlayEvidenceSectionRef>.of(sections);

  final String id;
  final String originalEvidenceId;
  final String sourceType;
  final String sourceId;
  final String label;
  String description;
  final List<PlayEvidenceSectionRef> sections;
  PlayEvidenceClassification classification;
  bool hasClassifyingSection;
  bool known;

  void addSection(PlayEvidenceSectionRef section) {
    if (sections.any((s) => s.id == section.id)) return;
    sections.add(section);
  }

  PlayEvidenceItem toItem() {
    final intent = PlayEvidenceLinkIntent.tryCreate(
      kindName: sourceType,
      entityId: sourceId,
    );
    return PlayEvidenceItem(
      id: id,
      originalEvidenceId: originalEvidenceId,
      source: PlayEvidenceSourceRef(
        sourceType: sourceType,
        sourceId: sourceId,
        label: label,
      ),
      sections: sections,
      classification: classification,
      description: description,
      evidenceAvailability: known
          ? PlayEvidenceAvailability.available
          : PlayEvidenceAvailability.unavailable,
      link: PlayEvidenceLink(
        availability: intent != null
            ? PlayEvidenceLinkAvailability.available
            : PlayEvidenceLinkAvailability.unavailable,
        intent: intent,
      ),
    );
  }
}
