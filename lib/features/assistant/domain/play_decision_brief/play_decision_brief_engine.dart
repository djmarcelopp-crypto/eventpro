import '../play_evidence_explorer/play_evidence_availability.dart';
import '../play_evidence_explorer/play_evidence_bundle.dart';
import '../play_evidence_explorer/play_evidence_classification.dart';
import '../play_evidence_explorer/play_evidence_explorer_result.dart';
import '../play_evidence_explorer/play_evidence_explorer_status.dart';
import '../play_evidence_explorer/play_evidence_item.dart';
import '../play_evidence_explorer/play_evidence_limitation.dart';
import '../play_response_builder/play_response_blueprint.dart';
import '../play_response_builder/play_response_item.dart';
import '../play_response_builder/play_response_limitation.dart';
import '../play_response_builder/play_response_section_kind.dart';
import 'play_decision_brief_coverage.dart';
import 'play_decision_brief_coverage_summary.dart';
import 'play_decision_brief_evidence_ref.dart';
import 'play_decision_brief_item.dart';
import 'play_decision_brief_model.dart';
import 'play_decision_brief_section.dart';
import 'play_decision_brief_section_kind.dart';
import 'play_decision_brief_stable_digest.dart';

/// FEATURE-016 — deterministic Decision Brief composition.
///
/// Matching 014→015 is structural only (evidenceRef.id / item.id / unique origin).
/// Never matches by text, claim, tokens, or similarity.
/// Low coverage never invents limitations.
class LocalPlayDecisionBriefEngine {
  const LocalPlayDecisionBriefEngine();

  static const attentionCap = 5;
  static const correlationsCap = 3;
  static const limitationsCap = 3;
  static const evidenceRefsPerItemCap = 3;
  static const semanticTotalCap = 11;

  /// Exact proven originTypes from FEATURE-014 highlights/timeline.
  static const Set<String> attentionOriginAllowlist = {
    'playContext.priority',
    'playContext.risk',
    'playContext.conflict',
    'playContext.insight',
    'executiveTimeline',
  };

  PlayDecisionBrief compose({
    required String messageId,
    required PlayResponseBlueprint blueprint,
    required PlayEvidenceExplorerResult evidenceResult,
    String? correlationId,
  }) {
    final collapsed = <int>[0];
    final bundle = evidenceResult.bundle;
    final uniqueEvidence = bundle?.allItems ?? const <PlayEvidenceItem>[];

    final attention = _buildAttention(
      blueprint: blueprint,
      evidence: uniqueEvidence,
      collapsed: collapsed,
    );
    final correlations = _buildCorrelations(
      blueprint: blueprint,
      evidence: uniqueEvidence,
      collapsed: collapsed,
    );
    final limitations = _buildLimitations(
      blueprint: blueprint,
      bundle: bundle,
      evidence: uniqueEvidence,
      collapsed: collapsed,
    );

    final capped = _applyCaps(
      attention: attention,
      correlations: correlations,
      limitations: limitations,
    );

    final coverageSummary = _buildCoverageSummary(
      evidenceResult: evidenceResult,
      uniqueEvidence: uniqueEvidence,
      bundle: bundle,
    );

    final overall = _overallCoverage(
      attention: capped.attention,
      correlations: capped.correlations,
      limitations: capped.limitations,
      summary: coverageSummary,
    );

    final sections = <PlayDecisionBriefSection>[
      if (capped.attention.isNotEmpty)
        PlayDecisionBriefSection(
          id: 'pdb-sec-attention',
          kind: PlayDecisionBriefSectionKind.attention,
          items: capped.attention,
        ),
      if (capped.correlations.isNotEmpty)
        PlayDecisionBriefSection(
          id: 'pdb-sec-correlations',
          kind: PlayDecisionBriefSectionKind.correlations,
          items: capped.correlations,
        ),
      PlayDecisionBriefSection(
        id: 'pdb-sec-coverage',
        kind: PlayDecisionBriefSectionKind.evidenceCoverage,
        items: const [],
      ),
      if (capped.limitations.isNotEmpty)
        PlayDecisionBriefSection(
          id: 'pdb-sec-limitations',
          kind: PlayDecisionBriefSectionKind.limitations,
          items: capped.limitations,
        ),
    ];

    final idMaterial = [
      messageId,
      blueprint.id,
      evidenceResult.status.name,
      for (final s in sections)
        '${s.kind.name}:${s.items.map((i) => i.id).join(',')}',
      coverageSummary.evidenceItemCount.toString(),
    ].join('|');

    return PlayDecisionBrief(
      id: 'pdb|${playDecisionBriefStableDigest(idMaterial)}',
      messageId: messageId,
      correlationId: correlationId,
      sections: sections,
      coverageSummary: coverageSummary,
      overallCoverage: overall,
      duplicateItemsCollapsed: collapsed[0],
    );
  }

  List<PlayDecisionBriefItem> _buildAttention({
    required PlayResponseBlueprint blueprint,
    required List<PlayEvidenceItem> evidence,
    required List<int> collapsed,
  }) {
    final out = <PlayDecisionBriefItem>[];
    final seen = <String>{};
    for (final section in blueprint.sections) {
      if (section.kind != PlayResponseSectionKind.highlights &&
          section.kind != PlayResponseSectionKind.timeline) {
        continue;
      }
      for (final item in section.items) {
        if (!attentionOriginAllowlist.contains(item.originType)) continue;
        if (!seen.add(item.id)) {
          collapsed[0]++;
          continue;
        }
        final refs = _linkEvidence(item, evidence);
        out.add(
          PlayDecisionBriefItem(
            id: _stableItemId(
              'att',
              '${item.id}|${item.originType}|${item.originId}|'
              '${normalizeDecisionBriefContent(item.content)}',
            ),
            title: item.content,
            originType: item.originType,
            originId: item.originId,
            coverage: _coverageFromRefs(refs),
            sectionKind: PlayDecisionBriefSectionKind.attention,
            sortRank: item.sortRank,
            relevanceRank: item.relevanceRank,
            severityLabel: item.severityLabel,
            recencyAt: item.recencyAt,
            evidenceRefs: refs,
          ),
        );
      }
    }
    out.sort(_compareItems);
    return out;
  }

  List<PlayDecisionBriefItem> _buildCorrelations({
    required PlayResponseBlueprint blueprint,
    required List<PlayEvidenceItem> evidence,
    required List<int> collapsed,
  }) {
    final out = <PlayDecisionBriefItem>[];
    final seen = <String>{};
    final consumedEvidenceIds = <String>{};

    // (a) Blueprint crossModuleInsights first — mark linked evidence as consumed.
    for (final section in blueprint.sections) {
      if (section.kind != PlayResponseSectionKind.crossModuleInsights) {
        continue;
      }
      for (final item in section.items) {
        if (!seen.add('bp:${item.id}')) {
          collapsed[0]++;
          continue;
        }
        final refs = _linkEvidence(item, evidence);
        for (final ref in refs) {
          consumedEvidenceIds.add(ref.evidenceItemId);
        }
        out.add(
          PlayDecisionBriefItem(
            id: _stableItemId(
              'corr',
              '${item.id}|${item.originType}|${item.originId}|'
              '${normalizeDecisionBriefContent(item.content)}',
            ),
            title: item.content,
            originType: item.originType,
            originId: item.originId,
            coverage: _coverageFromRefs(refs),
            sectionKind: PlayDecisionBriefSectionKind.correlations,
            sortRank: item.sortRank,
            relevanceRank: item.relevanceRank,
            severityLabel: item.severityLabel,
            recencyAt: item.recencyAt,
            evidenceRefs: refs,
          ),
        );
      }
    }

    // (b) FEATURE-015 correlation self-ref only when not already consumed.
    for (final ev in evidence) {
      if (ev.classification != PlayEvidenceClassification.correlation) {
        continue;
      }
      if (consumedEvidenceIds.contains(ev.id)) {
        collapsed[0]++;
        continue;
      }
      if (!seen.add('ev:${ev.id}')) {
        collapsed[0]++;
        continue;
      }
      final selfRef = PlayDecisionBriefEvidenceRef(
        evidenceItemId: ev.id,
        classification: ev.classification,
        evidenceAvailability: ev.evidenceAvailability,
      );
      out.add(
        PlayDecisionBriefItem(
          id: _stableItemId(
            'corr',
            '${ev.source.sourceType}|${ev.source.sourceId}|'
            '${normalizeDecisionBriefContent(ev.description)}|${ev.id}',
          ),
          title: ev.description,
          originType: ev.source.sourceType,
          originId: ev.source.sourceId,
          coverage: _coverageFromRefs([selfRef]),
          sectionKind: PlayDecisionBriefSectionKind.correlations,
          sortRank: 500,
          relevanceRank: 500,
          evidenceRefs: [selfRef],
        ),
      );
    }

    out.sort(_compareItems);
    return out;
  }

  List<PlayDecisionBriefItem> _buildLimitations({
    required PlayResponseBlueprint blueprint,
    required PlayEvidenceBundle? bundle,
    required List<PlayEvidenceItem> evidence,
    required List<int> collapsed,
  }) {
    final raw = <_LimAcc>[];

    for (final lim in blueprint.limitations) {
      raw.add(_LimAcc.fromResponse(lim));
    }
    if (bundle != null) {
      for (final lim in bundle.limitations) {
        raw.add(_LimAcc.fromEvidence(lim));
      }
    }
    for (final ev in evidence) {
      if (ev.classification != PlayEvidenceClassification.limitation) continue;
      raw.add(
        _LimAcc(
          id: ev.originalEvidenceId,
          code: ev.source.sourceId,
          message: ev.description,
          originType: 'limitation',
          originId: ev.source.sourceId,
          evidenceItemId: ev.id,
          classification: ev.classification,
          availability: ev.evidenceAvailability,
        ),
      );
    }

    final deduped = _dedupeLimitations(raw, collapsed);
    final out = <PlayDecisionBriefItem>[];
    for (final lim in deduped) {
      final refs = <PlayDecisionBriefEvidenceRef>[];
      if (lim.evidenceItemId != null) {
        refs.add(
          PlayDecisionBriefEvidenceRef(
            evidenceItemId: lim.evidenceItemId!,
            classification:
                lim.classification ?? PlayEvidenceClassification.limitation,
            evidenceAvailability:
                lim.availability ?? PlayEvidenceAvailability.unavailable,
          ),
        );
      } else {
        // Prefer structural link by limitation id → originalEvidenceId.
        final byId = evidence
            .where((e) => e.originalEvidenceId == lim.id)
            .toList();
        if (byId.length == 1) {
          final e = byId.first;
          refs.add(
            PlayDecisionBriefEvidenceRef(
              evidenceItemId: e.id,
              classification: e.classification,
              evidenceAvailability: e.evidenceAvailability,
            ),
          );
        }
      }
      out.add(
        PlayDecisionBriefItem(
          id: _stableLimitationId(lim),
          title: lim.message,
          originType: lim.originType,
          originId: lim.originId,
          coverage: _coverageFromRefs(refs),
          sectionKind: PlayDecisionBriefSectionKind.limitations,
          sortRank: 900,
          relevanceRank: 900,
          evidenceRefs: refs,
        ),
      );
    }
    out.sort(_compareItems);
    return out;
  }

  /// Structural 014→015 linking only. Never text/claim/similarity.
  List<PlayDecisionBriefEvidenceRef> _linkEvidence(
    PlayResponseItem item,
    List<PlayEvidenceItem> evidence,
  ) {
    final matched = <PlayEvidenceItem>[];

    // A — evidenceRef.id == originalEvidenceId
    if (item.evidenceRefs.isNotEmpty) {
      for (final ref in item.evidenceRefs) {
        for (final ev in evidence) {
          if (ev.originalEvidenceId == ref.id) {
            matched.add(ev);
          }
        }
      }
    } else {
      // B — item without refs: PlayResponseItem.id == originalEvidenceId
      for (final ev in evidence) {
        if (ev.originalEvidenceId == item.id) {
          matched.add(ev);
        }
      }
    }

    // C — unique originType + originId fallback (both non-empty)
    if (matched.isEmpty) {
      final ot = item.originType.trim();
      final oid = item.originId.trim();
      if (ot.isNotEmpty && oid.isNotEmpty) {
        final byOrigin = evidence
            .where(
              (e) =>
                  e.source.sourceType == ot && e.source.sourceId == oid,
            )
            .toList();
        if (byOrigin.length == 1) {
          matched.add(byOrigin.first);
        }
      }
    }

    // Dedupe by evidence item id, then sort before cap.
    final byId = <String, PlayEvidenceItem>{};
    for (final ev in matched) {
      byId.putIfAbsent(ev.id, () => ev);
    }
    final unique = byId.values.toList()..sort(_compareEvidenceForCap);
    final capped = unique.take(evidenceRefsPerItemCap).toList();
    return [
      for (final ev in capped)
        PlayDecisionBriefEvidenceRef(
          evidenceItemId: ev.id,
          classification: ev.classification,
          evidenceAvailability: ev.evidenceAvailability,
        ),
    ];
  }

  /// Usable ref = available AND classified (not unclassified).
  bool _isUsableRef(PlayDecisionBriefEvidenceRef r) =>
      r.evidenceAvailability == PlayEvidenceAvailability.available &&
      r.classification != PlayEvidenceClassification.unclassified;

  PlayDecisionBriefCoverage _coverageFromRefs(
    List<PlayDecisionBriefEvidenceRef> refs,
  ) {
    if (refs.isEmpty) return PlayDecisionBriefCoverage.unsupported;
    final usable = refs.where(_isUsableRef).length;
    if (usable == 0) return PlayDecisionBriefCoverage.unsupported;
    if (usable == refs.length) return PlayDecisionBriefCoverage.supported;
    return PlayDecisionBriefCoverage.partiallySupported;
  }

  PlayDecisionBriefCoverageSummary _buildCoverageSummary({
    required PlayEvidenceExplorerResult evidenceResult,
    required List<PlayEvidenceItem> uniqueEvidence,
    required PlayEvidenceBundle? bundle,
  }) {
    if (evidenceResult.status == PlayEvidenceExplorerStatus.noEvidence &&
        uniqueEvidence.isEmpty) {
      return const PlayDecisionBriefCoverageSummary(
        evidenceItemCount: 0,
        availableCount: 0,
        unavailableCount: 0,
        unclassifiedCount: 0,
        linkIntentCount: 0,
        duplicateEvidenceCollapsed: 0,
        overall: PlayDecisionBriefCoverage.unsupported,
      );
    }

    var available = 0;
    var unavailable = 0;
    var unclassified = 0;
    for (final e in uniqueEvidence) {
      if (e.evidenceAvailability == PlayEvidenceAvailability.available) {
        available++;
      } else {
        unavailable++;
      }
      if (e.classification == PlayEvidenceClassification.unclassified) {
        unclassified++;
      }
    }
    final linkIntents = bundle?.linkIntentCount ??
        uniqueEvidence.where((e) => e.link.intent != null).length;
    final dup = bundle?.duplicateEvidenceCollapsed ?? 0;

    // Usable evidence item = available + classified.
    final usableCount = uniqueEvidence
        .where(
          (e) =>
              e.evidenceAvailability == PlayEvidenceAvailability.available &&
              e.classification != PlayEvidenceClassification.unclassified,
        )
        .length;
    final overall = uniqueEvidence.isEmpty
        ? PlayDecisionBriefCoverage.unsupported
        : usableCount == 0
            ? PlayDecisionBriefCoverage.unsupported
            : usableCount == uniqueEvidence.length
                ? PlayDecisionBriefCoverage.supported
                : PlayDecisionBriefCoverage.partiallySupported;

    return PlayDecisionBriefCoverageSummary(
      evidenceItemCount: uniqueEvidence.length,
      availableCount: available,
      unavailableCount: unavailable,
      unclassifiedCount: unclassified,
      linkIntentCount: linkIntents,
      duplicateEvidenceCollapsed: dup,
      overall: overall,
    );
  }

  PlayDecisionBriefCoverage _overallCoverage({
    required List<PlayDecisionBriefItem> attention,
    required List<PlayDecisionBriefItem> correlations,
    required List<PlayDecisionBriefItem> limitations,
    required PlayDecisionBriefCoverageSummary summary,
  }) {
    if (limitations.isNotEmpty) {
      return PlayDecisionBriefCoverage.partiallySupported;
    }
    final relevant = [...attention, ...correlations];
    final anyUsable = relevant.any(
      (i) =>
          i.coverage == PlayDecisionBriefCoverage.supported ||
          i.coverage == PlayDecisionBriefCoverage.partiallySupported,
    );
    if (!anyUsable) {
      return PlayDecisionBriefCoverage.unsupported;
    }
    if (relevant.every(
          (i) => i.coverage == PlayDecisionBriefCoverage.supported,
        ) &&
        summary.overall == PlayDecisionBriefCoverage.supported) {
      return PlayDecisionBriefCoverage.supported;
    }
    return PlayDecisionBriefCoverage.partiallySupported;
  }

  String _stableItemId(String kind, String material) =>
      'pdb|${playDecisionBriefStableDigest('$kind|$material')}';

  String _stableLimitationId(_LimAcc lim) {
    final id = lim.id.trim();
    final code = lim.code.trim();
    final material = id.isNotEmpty
        ? 'id|$id'
        : code.isNotEmpty
            ? 'code|$code'
            : 'text|${normalizeDecisionBriefContent(lim.message)}';
    return _stableItemId('lim', material);
  }

  _CappedBuckets _applyCaps({
    required List<PlayDecisionBriefItem> attention,
    required List<PlayDecisionBriefItem> correlations,
    required List<PlayDecisionBriefItem> limitations,
  }) {
    var att = attention.take(attentionCap).toList();
    var corr = correlations.take(correlationsCap).toList();
    var lim = limitations.take(limitationsCap).toList();

    var total = att.length + corr.length + lim.length;
    while (total > semanticTotalCap) {
      if (lim.isNotEmpty) {
        lim = lim.sublist(0, lim.length - 1);
      } else if (corr.isNotEmpty) {
        corr = corr.sublist(0, corr.length - 1);
      } else if (att.isNotEmpty) {
        att = att.sublist(0, att.length - 1);
      } else {
        break;
      }
      total = att.length + corr.length + lim.length;
    }
    return _CappedBuckets(attention: att, correlations: corr, limitations: lim);
  }

  List<_LimAcc> _dedupeLimitations(List<_LimAcc> raw, List<int> collapsed) {
    final byId = <String, _LimAcc>{};
    final byCode = <String, _LimAcc>{};
    final byText = <String, _LimAcc>{};
    final out = <_LimAcc>[];

    for (final lim in raw) {
      final id = lim.id.trim();
      final code = lim.code.trim();
      if (id.isNotEmpty) {
        if (byId.containsKey(id)) {
          collapsed[0]++;
          continue;
        }
        byId[id] = lim;
        out.add(lim);
        continue;
      }
      if (code.isNotEmpty) {
        if (byCode.containsKey(code)) {
          collapsed[0]++;
          continue;
        }
        byCode[code] = lim;
        out.add(lim);
        continue;
      }
      final textKey = normalizeDecisionBriefContent(lim.message);
      if (textKey.isEmpty) continue;
      if (byText.containsKey(textKey)) {
        collapsed[0]++;
        continue;
      }
      byText[textKey] = lim;
      out.add(lim);
    }
    return out;
  }

  int _compareItems(PlayDecisionBriefItem a, PlayDecisionBriefItem b) {
    final bySort = a.sortRank.compareTo(b.sortRank);
    if (bySort != 0) return bySort;
    final byRel = a.relevanceRank.compareTo(b.relevanceRank);
    if (byRel != 0) return byRel;
    final ar = a.recencyAt;
    final br = b.recencyAt;
    if (ar != null && br != null) {
      final byRec = br.compareTo(ar);
      if (byRec != 0) return byRec;
    } else if (ar != null && br == null) {
      return -1;
    } else if (ar == null && br != null) {
      return 1;
    }
    return a.id.compareTo(b.id);
  }

  /// Sort evidence refs before cap:
  /// available classified → available unclassified → unavailable → precedence → id.
  int _compareEvidenceForCap(PlayEvidenceItem a, PlayEvidenceItem b) {
    final aAvail =
        a.evidenceAvailability == PlayEvidenceAvailability.available;
    final bAvail =
        b.evidenceAvailability == PlayEvidenceAvailability.available;
    final aClassified =
        a.classification != PlayEvidenceClassification.unclassified;
    final bClassified =
        b.classification != PlayEvidenceClassification.unclassified;

    int tier(bool avail, bool classified) {
      if (avail && classified) return 0;
      if (avail && !classified) return 1;
      return 2; // unavailable
    }

    final byTier = tier(aAvail, aClassified).compareTo(tier(bAvail, bClassified));
    if (byTier != 0) return byTier;
    final byPrec =
        b.classification.precedenceRank.compareTo(a.classification.precedenceRank);
    if (byPrec != 0) return byPrec;
    return a.id.compareTo(b.id);
  }
}

class _CappedBuckets {
  const _CappedBuckets({
    required this.attention,
    required this.correlations,
    required this.limitations,
  });

  final List<PlayDecisionBriefItem> attention;
  final List<PlayDecisionBriefItem> correlations;
  final List<PlayDecisionBriefItem> limitations;
}

class _LimAcc {
  const _LimAcc({
    required this.id,
    required this.code,
    required this.message,
    required this.originType,
    required this.originId,
    this.evidenceItemId,
    this.classification,
    this.availability,
  });

  factory _LimAcc.fromResponse(PlayResponseLimitation lim) => _LimAcc(
        id: lim.id,
        code: lim.code,
        message: lim.message,
        originType: 'limitation',
        originId: lim.code,
      );

  factory _LimAcc.fromEvidence(PlayEvidenceLimitation lim) => _LimAcc(
        id: lim.id,
        code: lim.code,
        message: lim.message,
        originType: 'limitation',
        originId: lim.code,
      );

  final String id;
  final String code;
  final String message;
  final String originType;
  final String originId;
  final String? evidenceItemId;
  final PlayEvidenceClassification? classification;
  final PlayEvidenceAvailability? availability;
}
