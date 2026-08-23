import 'play_response_blueprint.dart';
import 'play_response_composition_input.dart';
import 'play_response_composition_result.dart';
import 'play_response_composition_status.dart';
import 'play_response_evidence_ref.dart';
import 'play_response_item.dart';
import 'play_response_limitation.dart';
import 'play_response_section.dart';
import 'play_response_section_kind.dart';
import 'play_response_stable_digest.dart';

/// FEATURE-014 — deterministic composition (never invents facts / replyText).
///
/// **Ordering (when signals exist):**
/// 1. priority/severity (`sortRank`, lower first)
/// 2. relevance to intent/plan (`relevanceRank`, deterministic token overlap)
/// 3. recency (`recencyAt` from upstream Timeline moments — never wall-clock)
/// 4. stable id
///
/// Upstream modules still decide *which* facts exist; relevance here only
/// orders already-selected items — it does not invent scores beyond token
/// overlap with `intentTypeName` + `sourceText`.
///
/// **PlayContext categories:** same normalized text in different categories
/// (e.g. summary vs risk) remains two items (`playContext.summary` vs
/// `playContext.risk`); repeated text within one category collapses.
class LocalPlayResponseBuilderEngine {
  const LocalPlayResponseBuilderEngine();

  PlayResponseCompositionResult compose(PlayResponseCompositionInput input) {
    final limitations = <PlayResponseLimitation>[];
    final collapsed = <int>[0];

    final summaryItems = _summaryItems(input);
    final highlightItems = _highlightItems(input);
    final timelineItems = _timelineItems(input, collapsed);
    final insightItems = _insightItems(input, collapsed);
    final evidenceItems = _evidenceItems(input, timelineItems, insightItems);

    final hasSubstance =
        summaryItems.isNotEmpty ||
        highlightItems.isNotEmpty ||
        timelineItems.isNotEmpty ||
        insightItems.isNotEmpty;

    if (input.playContext == null &&
        (input.timeline == null || input.timeline!.empty) &&
        (input.crossModuleInsights == null ||
            input.crossModuleInsights!.empty)) {
      limitations.add(
        const PlayResponseLimitation(
          id: 'lim|insufficient|no-sources',
          code: 'insufficient_context',
          message:
              'Contexto DJ PRO AI insuficiente: nenhuma fonte consolidada disponível.',
        ),
      );
    } else if (!hasSubstance) {
      limitations.add(
        const PlayResponseLimitation(
          id: 'lim|insufficient|empty-sources',
          code: 'insufficient_context',
          message:
              'Fontes presentes, porém sem itens selecionáveis para a intenção.',
        ),
      );
    }

    // Partial limitations only when the source was planned but not delivered.
    if (input.timelinePlanned &&
        (input.timeline == null || input.timeline!.empty) &&
        hasSubstance) {
      limitations.add(
        const PlayResponseLimitation(
          id: 'lim|partial|timeline',
          code: 'timeline_unavailable',
          message: 'Linha do tempo executiva indisponível neste turno.',
        ),
      );
    }
    if (input.crossModuleInsightsPlanned &&
        (input.crossModuleInsights == null ||
            input.crossModuleInsights!.empty) &&
        hasSubstance) {
      limitations.add(
        const PlayResponseLimitation(
          id: 'lim|partial|insights',
          code: 'insights_unavailable',
          message: 'Insights entre módulos indisponíveis neste turno.',
        ),
      );
    }

    final sections = <PlayResponseSection>[
      if (summaryItems.isNotEmpty)
        PlayResponseSection(
          id: 'sec|${PlayResponseSectionKind.summary.name}',
          kind: PlayResponseSectionKind.summary,
          items: summaryItems,
        ),
      if (highlightItems.isNotEmpty)
        PlayResponseSection(
          id: 'sec|${PlayResponseSectionKind.highlights.name}',
          kind: PlayResponseSectionKind.highlights,
          items: highlightItems,
        ),
      if (timelineItems.isNotEmpty)
        PlayResponseSection(
          id: 'sec|${PlayResponseSectionKind.timeline.name}',
          kind: PlayResponseSectionKind.timeline,
          items: timelineItems,
        ),
      if (insightItems.isNotEmpty)
        PlayResponseSection(
          id: 'sec|${PlayResponseSectionKind.crossModuleInsights.name}',
          kind: PlayResponseSectionKind.crossModuleInsights,
          items: insightItems,
        ),
      if (evidenceItems.isNotEmpty)
        PlayResponseSection(
          id: 'sec|${PlayResponseSectionKind.evidence.name}',
          kind: PlayResponseSectionKind.evidence,
          items: evidenceItems,
        ),
    ];

    if (limitations.isNotEmpty) {
      sections.add(
        PlayResponseSection(
          id: 'sec|${PlayResponseSectionKind.limitations.name}',
          kind: PlayResponseSectionKind.limitations,
          items: [
            for (final lim in limitations)
              PlayResponseItem(
                id: 'item|limitation|${lim.id}',
                originType: 'limitation',
                originId: lim.id,
                content: lim.message,
                sortRank: 0,
                limited: true,
                relevanceRank: 0,
              ),
          ],
        ),
      );
    }

    sections.sort((a, b) => a.kind.displayOrder.compareTo(b.kind.displayOrder));

    final blueprintId = _blueprintId(input);
    final empty = sections.every(
      (s) => s.kind == PlayResponseSectionKind.limitations || s.items.isEmpty,
    );

    final status = !hasSubstance
        ? PlayResponseCompositionStatus.insufficientContext
        : PlayResponseCompositionStatus.composed;

    return PlayResponseCompositionResult(
      status: status,
      blueprint: PlayResponseBlueprint(
        id: blueprintId,
        sections: sections,
        limitations: limitations,
        empty: empty && limitations.isEmpty,
      ),
      duplicateItemsCollapsed: collapsed[0],
    );
  }

  String _blueprintId(PlayResponseCompositionInput input) {
    final material = [
      input.intentTypeName,
      input.correlationId ?? '',
      'ctx:${input.playContext != null}',
      'tl:${input.timeline?.id ?? 'none'}',
      'cmi:${input.crossModuleInsights?.id ?? 'none'}',
      'plan:${input.planModuleIds.join(',')}',
    ].join('|');
    return 'prb|${playResponseStableDigest(material)}';
  }

  List<PlayResponseItem> _summaryItems(PlayResponseCompositionInput input) {
    final ctx = input.playContext;
    if (ctx == null) return const [];
    final out = <PlayResponseItem>[];
    for (final text in ctx.summaries) {
      final frag = playResponseContentIdFragment(text);
      out.add(
        PlayResponseItem(
          id: 'item|context|summary|$frag',
          originType: 'playContext.summary',
          originId: '',
          content: text,
          sortRank: 50,
          relevanceRank: _relevanceRank(text, input),
        ),
      );
    }
    return _dedupeItems(_sortItems(out), null);
  }

  List<PlayResponseItem> _highlightItems(PlayResponseCompositionInput input) {
    final ctx = input.playContext;
    if (ctx == null) return const [];
    final out = <PlayResponseItem>[];
    void addAll(String kind, List<String> values, int baseRank) {
      for (final text in values) {
        final frag = playResponseContentIdFragment(text);
        out.add(
          PlayResponseItem(
            id: 'item|context|$kind|$frag',
            originType: 'playContext.$kind',
            originId: '',
            content: text,
            sortRank: baseRank,
            relevanceRank: _relevanceRank(text, input),
          ),
        );
      }
    }

    addAll('priority', ctx.priorities, 0);
    addAll('risk', ctx.risks, 100);
    addAll('conflict', ctx.conflicts, 200);
    addAll('insight', ctx.insights, 300);
    return _dedupeItems(_sortItems(out), null);
  }

  List<PlayResponseItem> _timelineItems(
    PlayResponseCompositionInput input,
    List<int> collapsed,
  ) {
    final timeline = input.timeline;
    if (timeline == null || timeline.empty) return const [];
    final raw = <PlayResponseItem>[
      for (final e in timeline.entries)
        PlayResponseItem(
          id: 'item|timeline|${e.id}',
          originType: 'executiveTimeline',
          originId: e.id,
          content: '${e.title}: ${e.description}',
          sortRank: e.priority.sortRank,
          severityLabel: e.priority.labelPt,
          relevanceRank: _relevanceRank('${e.title} ${e.description}', input),
          recencyAt: e.moment.at.toUtc(),
          evidenceRefs: [
            PlayResponseEvidenceRef(
              id: 'ev|timeline|${e.id}',
              sourceType: 'executiveTimeline',
              sourceId: e.id,
              claim: e.title,
            ),
          ],
        ),
    ];
    return _dedupeItems(_sortItems(raw), collapsed);
  }

  List<PlayResponseItem> _insightItems(
    PlayResponseCompositionInput input,
    List<int> collapsed,
  ) {
    final pack = input.crossModuleInsights;
    if (pack == null || pack.empty) return const [];
    final raw = <PlayResponseItem>[
      for (final i in pack.insights)
        PlayResponseItem(
          id: 'item|cmi|${i.id}',
          originType: 'crossModuleInsights',
          originId: i.id,
          content: '${i.title}: ${i.description}',
          sortRank: i.severity.sortRank,
          severityLabel: i.severity.labelPt,
          relevanceRank: _relevanceRank('${i.title} ${i.description}', input),
          evidenceRefs: [
            for (final ev in i.evidences)
              PlayResponseEvidenceRef(
                id: 'ev|cmi|${ev.id}',
                sourceType: ev.source.name,
                sourceId: ev.id,
                claim: ev.claim,
              ),
          ],
        ),
    ];
    return _dedupeItems(_sortItems(raw), collapsed);
  }

  List<PlayResponseItem> _evidenceItems(
    PlayResponseCompositionInput input,
    List<PlayResponseItem> timelineItems,
    List<PlayResponseItem> insightItems,
  ) {
    final pack = input.crossModuleInsights;
    final seen = <String>{};
    final out = <PlayResponseItem>[];
    void take(PlayResponseEvidenceRef ref, int rank) {
      if (!seen.add(ref.id)) return;
      out.add(
        PlayResponseItem(
          id: 'item|evidence|${ref.id}',
          originType: ref.sourceType,
          originId: ref.sourceId,
          content: ref.claim,
          sortRank: rank,
          relevanceRank: _relevanceRank(ref.claim, input),
          evidenceRefs: [ref],
        ),
      );
    }

    var r = 0;
    for (final i in insightItems) {
      for (final ev in i.evidenceRefs) {
        take(ev, r++);
      }
    }
    for (final i in timelineItems) {
      for (final ev in i.evidenceRefs) {
        take(ev, r++);
      }
    }
    if (pack != null) {
      for (final insight in pack.insights) {
        for (final ev in insight.evidences) {
          take(
            PlayResponseEvidenceRef(
              id: 'ev|cmi|${ev.id}',
              sourceType: ev.source.name,
              sourceId: ev.id,
              claim: ev.claim,
            ),
            r++,
          );
        }
      }
    }
    return _sortItems(out);
  }

  int _relevanceRank(String content, PlayResponseCompositionInput input) {
    final hay = normalizeResponseContent(
      '${input.intentTypeName} ${input.sourceText} ${input.planModuleIds.join(' ')}',
    );
    final needle = normalizeResponseContent(content);
    if (needle.isEmpty) return 1000;
    var score = 1000;
    for (final token in hay.split(RegExp(r'[^a-z0-9áàâãéêíóôõúç]+'))) {
      if (token.length < 4) continue;
      if (needle.contains(token)) score -= 10;
    }
    if (score < 0) return 0;
    return score;
  }

  List<PlayResponseItem> _sortItems(List<PlayResponseItem> items) {
    final copy = [...items];
    copy.sort((a, b) {
      final bySeverity = a.sortRank.compareTo(b.sortRank);
      if (bySeverity != 0) return bySeverity;
      final byRelevance = a.relevanceRank.compareTo(b.relevanceRank);
      if (byRelevance != 0) return byRelevance;
      final aRec = a.recencyAt;
      final bRec = b.recencyAt;
      if (aRec != null && bRec != null) {
        final byRecency = bRec.compareTo(aRec); // newer first
        if (byRecency != 0) return byRecency;
      } else if (aRec != null && bRec == null) {
        return -1;
      } else if (aRec == null && bRec != null) {
        return 1;
      }
      return a.id.compareTo(b.id);
    });
    return List.unmodifiable(copy);
  }

  List<PlayResponseItem> _dedupeItems(
    List<PlayResponseItem> items,
    List<int>? collapsed,
  ) {
    final byKey = <String, PlayResponseItem>{};
    var drops = 0;
    for (final item in items) {
      final existing = byKey[item.dedupeKey];
      if (existing == null) {
        byKey[item.dedupeKey] = item;
        continue;
      }
      drops++;
      final mergedRefs = <PlayResponseEvidenceRef>[...existing.evidenceRefs];
      final seenEv = {for (final e in mergedRefs) e.id};
      for (final e in item.evidenceRefs) {
        if (seenEv.add(e.id)) mergedRefs.add(e);
      }
      mergedRefs.sort((a, b) => a.id.compareTo(b.id));
      final keepFirst = existing.id.compareTo(item.id) <= 0;
      byKey[item.dedupeKey] = PlayResponseItem(
        id: keepFirst ? existing.id : item.id,
        originType: existing.originType,
        originId: existing.originId,
        content: existing.content,
        sortRank: existing.sortRank <= item.sortRank
            ? existing.sortRank
            : item.sortRank,
        severityLabel: existing.severityLabel ?? item.severityLabel,
        evidenceRefs: mergedRefs,
        limited: existing.limited || item.limited,
        relevanceRank: existing.relevanceRank <= item.relevanceRank
            ? existing.relevanceRank
            : item.relevanceRank,
        recencyAt: _newer(existing.recencyAt, item.recencyAt),
      );
    }
    if (collapsed != null) collapsed[0] += drops;
    // LinkedHashMap iteration order is insertion order — re-sort explicitly.
    return _sortItems(byKey.values.toList());
  }

  DateTime? _newer(DateTime? a, DateTime? b) {
    if (a == null) return b;
    if (b == null) return a;
    return a.isAfter(b) ? a : b;
  }
}
