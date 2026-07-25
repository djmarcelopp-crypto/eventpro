import '../play_decision_brief/play_decision_brief.dart';
import '../play_evidence_explorer/play_evidence_explorer.dart';
import '../play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../play_follow_up_continuity/play_follow_up_continuity.dart';
import '../play_response_builder/play_response_builder.dart';
import '../play_turn_integrity/play_turn_integrity.dart';
import 'play_grounded_context_budget.dart';
import 'play_grounded_context_entry.dart';
import 'play_grounded_context_pack_input.dart';
import 'play_grounded_context_pack_model.dart';
import 'play_grounded_context_pack_status.dart';
import 'play_grounded_context_sanitizer.dart';
import 'play_grounded_context_source.dart';
import 'play_grounded_context_source_ref.dart';
import 'play_grounded_context_stable_digest.dart';
import 'play_grounded_context_types.dart';

/// FEATURE-021 — engine compose outcome (internal).
class PlayGroundedContextEngineOutput {
  const PlayGroundedContextEngineOutput({
    required this.status,
    this.pack,
    this.duplicatesCollapsed = 0,
    this.continuityRejected = 0,
    this.materialSanitizations = 0,
    this.truncatedEntries = 0,
    this.truncatedByBudget = 0,
    this.sourcesExcludedByBudget = 0,
  });

  final PlayGroundedContextPackStatus status;
  final PlayGroundedContextPack? pack;
  final int duplicatesCollapsed;
  final int continuityRejected;
  final int materialSanitizations;
  final int truncatedEntries;
  final int truncatedByBudget;
  final int sourcesExcludedByBudget;
}

class _Candidate {
  _Candidate({
    required this.kind,
    required this.support,
    required this.rawText,
    required this.opaqueEvidenceKeys,
    required this.linkedSourceKeys,
  });

  final PlayGroundedContextEntryKind kind;
  PlayGroundedContextSupport support;
  final String rawText;
  final List<String> opaqueEvidenceKeys;
  final List<String> linkedSourceKeys;
}

/// FEATURE-021 — deterministic grounded pack composition.
class LocalPlayGroundedContextPackEngine {
  const LocalPlayGroundedContextPackEngine({
    this.sanitizer = const PlayGroundedContextSanitizer(),
  });

  final PlayGroundedContextSanitizer sanitizer;

  PlayGroundedContextEngineOutput compose(PlayGroundedContextPackInput input) {
    final gate020 = _gate020(input);
    if (gate020 != null) {
      return const PlayGroundedContextEngineOutput(
        status: PlayGroundedContextPackStatus.integrityBlocked,
      );
    }

    final gate014 = _gate014(input);
    if (gate014 != null) {
      return const PlayGroundedContextEngineOutput(
        status: PlayGroundedContextPackStatus.prerequisitesUnavailable,
      );
    }

    final integrityReportId = input.turnIntegrityResult!.report!.id;
    var continuityRejected = 0;
    var materialSanitizations = 0;
    var truncatedEntries = 0;
    var truncatedByBudget = 0;
    var sourcesExcludedByBudget = 0;
    var duplicatesCollapsed = 0;

    final sourcesById = <String, PlayGroundedContextSource>{};
    void addSource(PlayGroundedContextSource s) {
      sourcesById.putIfAbsent(s.id, () => s);
    }

    PlayGroundedContextSource nativeSource({
      required PlayGroundedContextSourceKind kind,
      required String identityMaterial,
    }) {
      final ref = PlayGroundedContextSourceRef(
        sourceKind: kind,
        associationKind: PlayGroundedContextAssociationKind.none,
        opaqueSourceIdentity: playGroundedOpaqueSourceIdentity(
          identityMaterial,
        ),
        opaqueEvidenceKeys: const [],
        consulted: false,
      );
      final source = PlayGroundedContextSource(ref: ref);
      addSource(source);
      return source;
    }

    // 019 provenance sources (structural only; identity from sourceLink.id).
    final link = input.linkCoverageResult?.coverage;
    if (link != null &&
        link.messageId == input.playMessageId &&
        !_bilateralConflict(input.correlationId, link.correlationId)) {
      for (final assoc in link.associations) {
        final identity = playGroundedOpaqueSourceIdentity(
          'sourceLink|${assoc.sourceLink.id}',
        );
        if (assoc.associationKind ==
            PlayEvidenceLinkAssociationKind.consultedSource) {
          addSource(
            PlayGroundedContextSource(
              ref: PlayGroundedContextSourceRef(
                sourceKind: PlayGroundedContextSourceKind.linkCoverage,
                associationKind:
                    PlayGroundedContextAssociationKind.consultedSource,
                opaqueSourceIdentity: identity,
                opaqueEvidenceKeys: const [],
                consulted: true,
              ),
            ),
          );
        } else if (assoc.associationKind ==
            PlayEvidenceLinkAssociationKind.exactEvidenceMatch) {
          final keys = [
            for (final eid in assoc.evidenceItemIds)
              playGroundedOpaqueKey('evidenceItem|$eid'),
          ];
          addSource(
            PlayGroundedContextSource(
              ref: PlayGroundedContextSourceRef(
                sourceKind: PlayGroundedContextSourceKind.linkCoverage,
                associationKind:
                    PlayGroundedContextAssociationKind.exactEvidenceMatch,
                opaqueSourceIdentity: identity,
                opaqueEvidenceKeys: keys,
                consulted: false,
              ),
            ),
          );
        }
      }
    }

    final candidates = <_Candidate>[];

    // 014 limitations (list) + response facts (sections except limitations).
    final bp = input.compositionResult!.blueprint!;
    for (final lim in bp.limitations) {
      final native = nativeSource(
        kind: PlayGroundedContextSourceKind.response,
        identityMaterial: 'responseLimitation|${lim.id}',
      );
      candidates.add(
        _Candidate(
          kind: PlayGroundedContextEntryKind.limitation,
          support: PlayGroundedContextSupport.structuralOnly,
          rawText: lim.message,
          opaqueEvidenceKeys: const [],
          linkedSourceKeys: [native.ref.opaqueKey],
        ),
      );
    }
    for (final section in bp.sections) {
      if (section.kind == PlayResponseSectionKind.limitations) {
        continue;
      }
      for (final item in section.items) {
        final native = nativeSource(
          kind: PlayGroundedContextSourceKind.response,
          identityMaterial: 'responseItem|${item.id}',
        );
        candidates.add(
          _Candidate(
            kind: PlayGroundedContextEntryKind.responseFact,
            support: PlayGroundedContextSupport.supported,
            rawText: item.content,
            opaqueEvidenceKeys: const [],
            linkedSourceKeys: [native.ref.opaqueKey],
          ),
        );
      }
    }

    // 015 evidence
    final ev = input.evidenceResult;
    final bundle = ev?.bundle;
    if (ev != null &&
        bundle != null &&
        !bundle.empty &&
        bundle.messageId == input.playMessageId &&
        !_bilateralConflict(input.correlationId, bundle.correlationId) &&
        (ev.status == PlayEvidenceExplorerStatus.available ||
            ev.status == PlayEvidenceExplorerStatus.partial)) {
      for (final item in bundle.allItems) {
        if (item.classification == PlayEvidenceClassification.unclassified) {
          continue;
        }
        if (item.evidenceAvailability == PlayEvidenceAvailability.unavailable) {
          continue;
        }
        final kind = switch (item.classification) {
          PlayEvidenceClassification.fact =>
            PlayGroundedContextEntryKind.evidenceFact,
          PlayEvidenceClassification.correlation =>
            PlayGroundedContextEntryKind.correlation,
          PlayEvidenceClassification.limitation =>
            PlayGroundedContextEntryKind.limitation,
          PlayEvidenceClassification.unclassified =>
            PlayGroundedContextEntryKind.evidenceFact,
        };
        final support =
            item.classification == PlayEvidenceClassification.limitation
            ? PlayGroundedContextSupport.structuralOnly
            : PlayGroundedContextSupport.supported;
        final evidenceKey = playGroundedOpaqueKey('evidenceItem|${item.id}');
        final native = nativeSource(
          kind: PlayGroundedContextSourceKind.evidence,
          identityMaterial: 'evidenceItem|${item.id}',
        );
        final linked = <String>{native.ref.opaqueKey};
        for (final s in sourcesById.values) {
          if (s.ref.associationKind ==
                  PlayGroundedContextAssociationKind.exactEvidenceMatch &&
              s.ref.opaqueEvidenceKeys.contains(evidenceKey)) {
            linked.add(s.ref.opaqueKey);
          }
        }
        candidates.add(
          _Candidate(
            kind: kind,
            support: support,
            rawText: item.description,
            opaqueEvidenceKeys: [evidenceKey],
            linkedSourceKeys: linked.toList()..sort(),
          ),
        );
      }
    }

    // 016 decisions
    final db = input.decisionBriefResult;
    final brief = db?.brief;
    if (db != null &&
        brief != null &&
        brief.messageId == input.playMessageId &&
        !_bilateralConflict(input.correlationId, brief.correlationId) &&
        (db.status == PlayDecisionBriefStatus.available ||
            db.status == PlayDecisionBriefStatus.partial)) {
      for (final section in brief.sections) {
        if (section.kind == PlayDecisionBriefSectionKind.evidenceCoverage) {
          continue;
        }
        for (final item in section.items) {
          if (item.coverage == PlayDecisionBriefCoverage.unsupported) {
            continue;
          }
          final support = switch (item.coverage) {
            PlayDecisionBriefCoverage.supported =>
              PlayGroundedContextSupport.supported,
            PlayDecisionBriefCoverage.partiallySupported =>
              PlayGroundedContextSupport.partiallySupported,
            PlayDecisionBriefCoverage.unsupported =>
              PlayGroundedContextSupport.structuralOnly,
          };
          final native = nativeSource(
            kind: PlayGroundedContextSourceKind.decision,
            identityMaterial: 'decisionItem|${item.id}',
          );
          candidates.add(
            _Candidate(
              kind: PlayGroundedContextEntryKind.decision,
              support: support,
              rawText: item.title,
              opaqueEvidenceKeys: const [],
              linkedSourceKeys: [native.ref.opaqueKey],
            ),
          );
        }
      }
    }

    // 018 continuity
    final contRes = input.continuationResult;
    final cont = contRes?.continuation;
    final continuityOk =
        contRes != null &&
        contRes.status == PlayFollowUpContinuationStatus.attached &&
        cont != null &&
        cont.playMessageId == input.playMessageId &&
        cont.correlationId == input.correlationId &&
        input.userMessageId != null &&
        input.userMessageId == cont.userMessageId;
    if (contRes != null && !continuityOk) {
      continuityRejected++;
    } else if (continuityOk) {
      final native = nativeSource(
        kind: PlayGroundedContextSourceKind.continuity,
        identityMaterial: 'continuation|${cont.id}',
      );
      candidates.add(
        _Candidate(
          kind: PlayGroundedContextEntryKind.continuity,
          support: PlayGroundedContextSupport.structuralOnly,
          rawText: 'continuity:${cont.status.name}:${cont.anchor.kind.name}',
          opaqueEvidenceKeys: const [],
          linkedSourceKeys: [native.ref.opaqueKey],
        ),
      );
    }

    // Sanitize + build provisional entries, then dedupe
    final byDedupe = <String, PlayGroundedContextEntry>{};
    final provisional = <PlayGroundedContextEntry>[];

    for (final c in candidates) {
      final sanitized = sanitizer.sanitize(
        c.rawText,
        maxScalars: PlayGroundedContextBudget.maxScalarsPerEntry,
      );
      if (sanitized.text.isEmpty) continue;
      if (sanitized.materialControlRemoval) materialSanitizations++;
      if (sanitized.truncated) truncatedEntries++;

      final entry = PlayGroundedContextEntry(
        kind: c.kind,
        support: c.support,
        text: sanitized.text,
        truncated: sanitized.truncated,
        opaqueSourceKeys: c.linkedSourceKeys,
        opaqueEvidenceKeys: c.opaqueEvidenceKeys,
      );

      final existing = byDedupe[entry.dedupeKey];
      if (existing == null) {
        byDedupe[entry.dedupeKey] = entry;
        provisional.add(entry);
      } else {
        duplicatesCollapsed++;
        final mergedSupport = PlayGroundedContextSupport.moreConservative(
          existing.support,
          entry.support,
        );
        final src = {
          ...existing.opaqueSourceKeys,
          ...entry.opaqueSourceKeys,
        }.toList()..sort();
        final evk = {
          ...existing.opaqueEvidenceKeys,
          ...entry.opaqueEvidenceKeys,
        }.toList()..sort();
        final merged = PlayGroundedContextEntry(
          kind: existing.kind,
          support: mergedSupport,
          text: existing.text,
          truncated: existing.truncated || entry.truncated,
          opaqueSourceKeys: src,
          opaqueEvidenceKeys: evk,
        );
        byDedupe[entry.dedupeKey] = merged;
        final idx = provisional.indexWhere(
          (e) => e.dedupeKey == entry.dedupeKey,
        );
        if (idx >= 0) provisional[idx] = merged;
      }
    }

    provisional.sort((a, b) {
      final byKind = a.kind.sortRank.compareTo(b.kind.sortRank);
      if (byKind != 0) return byKind;
      final bySup = b.support.conservativeRank.compareTo(
        a.support.conservativeRank,
      );
      if (bySup != 0) return bySup;
      return a.id.compareTo(b.id);
    });

    // Budget select
    final selected = <PlayGroundedContextEntry>[];
    var totalScalars = 0;
    final kindCounts = <PlayGroundedContextEntryKind, int>{};
    var evidencePool = 0;

    for (final e in provisional) {
      if (selected.length >= PlayGroundedContextBudget.maxEntries) {
        truncatedByBudget++;
        continue;
      }
      if (PlayGroundedContextBudget.sharesEvidencePool(e.kind)) {
        if (evidencePool >=
            PlayGroundedContextBudget.maxEvidenceAndCorrelation) {
          truncatedByBudget++;
          continue;
        }
      } else {
        final q = PlayGroundedContextBudget.quotaFor(e.kind);
        final used = kindCounts[e.kind] ?? 0;
        if (used >= q) {
          truncatedByBudget++;
          continue;
        }
      }
      if (totalScalars + e.scalarCount >
          PlayGroundedContextBudget.maxTotalScalars) {
        truncatedByBudget++;
        continue;
      }
      selected.add(e);
      totalScalars += e.scalarCount;
      kindCounts[e.kind] = (kindCounts[e.kind] ?? 0) + 1;
      if (PlayGroundedContextBudget.sharesEvidencePool(e.kind)) {
        evidencePool++;
      }
    }

    // Source cap: referenced by entries first, then consulted pack-level.
    final neededKeys = <String>{};
    for (final e in selected) {
      neededKeys.addAll(e.opaqueSourceKeys);
    }
    final referenced =
        sourcesById.values
            .where((s) => neededKeys.contains(s.ref.opaqueKey))
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    final consultedOnly =
        sourcesById.values
            .where((s) => s.consulted && !neededKeys.contains(s.ref.opaqueKey))
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));

    final keptSources = <PlayGroundedContextSource>[];
    void take(List<PlayGroundedContextSource> group) {
      for (final s in group) {
        if (keptSources.length >= PlayGroundedContextBudget.maxSources) {
          sourcesExcludedByBudget++;
          continue;
        }
        keptSources.add(s);
      }
    }

    take(referenced);
    take(consultedOnly);

    final retainedKeys = {for (final s in keptSources) s.ref.opaqueKey};

    // Rebuild entries with retained source keys only (before final pgce/pgcp).
    final rebuilt = <PlayGroundedContextEntry>[
      for (final e in selected)
        PlayGroundedContextEntry(
          kind: e.kind,
          support: e.support,
          text: e.text,
          truncated: e.truncated,
          opaqueSourceKeys: [
            for (final k in e.opaqueSourceKeys)
              if (retainedKeys.contains(k)) k,
          ],
          opaqueEvidenceKeys: e.opaqueEvidenceKeys,
        ),
    ];

    if (rebuilt.isEmpty) {
      return PlayGroundedContextEngineOutput(
        status: PlayGroundedContextPackStatus.noContext,
        duplicatesCollapsed: duplicatesCollapsed,
        continuityRejected: continuityRejected,
        materialSanitizations: materialSanitizations,
        truncatedEntries: truncatedEntries,
        truncatedByBudget: truncatedByBudget,
        sourcesExcludedByBudget: sourcesExcludedByBudget,
      );
    }

    final pack = PlayGroundedContextPack(
      playMessageId: input.playMessageId,
      correlationId: input.correlationId,
      integrityReportId: integrityReportId,
      entries: rebuilt,
      sources: keptSources,
      truncatedEntries: truncatedEntries,
      truncatedByBudget: truncatedByBudget,
      materialSanitizations: materialSanitizations,
      duplicatesCollapsed: duplicatesCollapsed,
      continuityRejected: continuityRejected,
      sourcesExcludedByBudget: sourcesExcludedByBudget,
    );

    final limited =
        input.turnIntegrityResult!.status ==
            PlayTurnIntegrityStatus.consistentWithLimitations ||
        truncatedEntries > 0 ||
        truncatedByBudget > 0 ||
        materialSanitizations > 0 ||
        continuityRejected > 0 ||
        sourcesExcludedByBudget > 0;

    return PlayGroundedContextEngineOutput(
      status: limited
          ? PlayGroundedContextPackStatus.readyWithLimitations
          : PlayGroundedContextPackStatus.ready,
      pack: pack,
      duplicatesCollapsed: duplicatesCollapsed,
      continuityRejected: continuityRejected,
      materialSanitizations: materialSanitizations,
      truncatedEntries: truncatedEntries,
      truncatedByBudget: truncatedByBudget,
      sourcesExcludedByBudget: sourcesExcludedByBudget,
    );
  }

  String? _gate020(PlayGroundedContextPackInput input) {
    final r = input.turnIntegrityResult;
    if (r == null) return 'null';
    final status = r.status;
    final report = r.report;
    if (status != PlayTurnIntegrityStatus.consistent &&
        status != PlayTurnIntegrityStatus.consistentWithLimitations) {
      return 'status';
    }
    if (report == null) return 'report';
    if (report.playMessageId != input.playMessageId) return 'msg';
    if (report.correlationId != input.correlationId) return 'corr';
    if (status == PlayTurnIntegrityStatus.consistent) {
      if (report.errorCount != 0 || report.warningCount != 0) {
        return 'incoherent';
      }
    } else {
      if (report.errorCount != 0 || report.warningCount < 1) {
        return 'incoherent';
      }
    }
    return null;
  }

  String? _gate014(PlayGroundedContextPackInput input) {
    final c = input.compositionResult;
    if (c == null) return 'null';
    switch (c.status) {
      case PlayResponseCompositionStatus.capabilityDisabled:
      case PlayResponseCompositionStatus.internalFallback:
        return 'blocked';
      case PlayResponseCompositionStatus.composed:
      case PlayResponseCompositionStatus.insufficientContext:
        break;
    }
    final bp = c.blueprint;
    if (bp == null) return 'noBp';
    if (bp.empty) {
      if (bp.limitations.isNotEmpty || bp.itemCount > 0) {
        return 'emptyIncoherent';
      }
      return 'empty';
    }
    if (bp.limitations.isEmpty && bp.itemCount == 0) return 'unusable';
    return null;
  }

  bool _bilateralConflict(String inputCorr, String? artifactCorr) {
    if (artifactCorr == null) return false;
    return artifactCorr != inputCorr;
  }
}
