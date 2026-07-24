import '../play_decision_brief/play_decision_brief_coverage.dart';
import '../play_decision_brief/play_decision_brief_result.dart';
import '../play_decision_brief/play_decision_brief_section_kind.dart';
import '../play_evidence_explorer/play_evidence_availability.dart';
import '../play_evidence_explorer/play_evidence_classification.dart';
import '../play_evidence_explorer/play_evidence_explorer_result.dart';
import '../play_evidence_explorer/play_evidence_explorer_status.dart';
import '../play_response_builder/play_response_blueprint.dart';
import 'play_guided_follow_up.dart';
import 'play_guided_follow_up_kind.dart';
import 'play_guided_follow_up_trigger.dart';
import 'play_guided_follow_ups_input.dart';
import 'play_guided_follow_ups_set.dart';
import 'play_guided_follow_ups_stable_digest.dart';

/// FEATURE-017 — deterministic follow-up composition from structured signals only.
///
/// Never reads message/content/title/description/claim/user text for trigger,
/// copy, or priority — only codes, enums, counts, and statuses.
class LocalPlayGuidedFollowUpsEngine {
  const LocalPlayGuidedFollowUpsEngine();

  static const maxFollowUps = 3;

  PlayGuidedFollowUpsSet compose(PlayGuidedFollowUpsInput input) {
    final collapsed = <int>[0];
    final candidates = <_Cand>[];

    if (input.hasUsableBlueprint) {
      candidates.addAll(_fromLimitations(input.blueprint!));
    }

    var suppressCoverageTriggers = false;
    if (input.hasReadableDecisionBrief) {
      final briefResult = input.decisionBriefResult!;
      final coverageCands = _fromDecisionBrief(briefResult);
      // G11: fully supported suppresses only G5/G8 (coverage kinds), not 014/015.
      if (_isFullySupported(briefResult)) {
        suppressCoverageTriggers = true;
      }
      if (!suppressCoverageTriggers) {
        candidates.addAll(coverageCands);
      }
    }

    if (input.hasUsableEvidence) {
      candidates.addAll(
        _fromEvidence(
          input.evidenceResult!,
          otherContextUsable:
              input.hasUsableBlueprint || input.hasReadableDecisionBrief,
        ),
      );
    }

    final merged = _mergeByKind(candidates, collapsed);
    merged.sort((a, b) {
      final byRank = a.priorityRank.compareTo(b.priorityRank);
      if (byRank != 0) return byRank;
      return a.kind.name.compareTo(b.kind.name);
    });

    final limited = merged.length > maxFollowUps;
    final capped = merged.take(maxFollowUps).toList();
    final items = [
      for (final c in capped)
        PlayGuidedFollowUp(
          messageId: input.messageId,
          kind: c.kind,
          triggers: c.triggers,
          priorityRank: c.priorityRank,
        ),
    ];

    final setId = 'pgfs|${playGuidedFollowUpStableDigest(
      '${input.messageId}|${items.map((i) => i.id).join(',')}',
    )}';

    // Observation flags for limited sets are handled in facade via item count.
    assert(!limited || items.length == maxFollowUps);

    return PlayGuidedFollowUpsSet(
      id: setId,
      messageId: input.messageId,
      correlationId: input.correlationId,
      items: items,
      duplicatesCollapsed: collapsed[0],
      limited: limited,
    );
  }

  List<_Cand> _fromLimitations(PlayResponseBlueprint blueprint) {
    final out = <_Cand>[];
    for (final lim in blueprint.limitations) {
      final code = lim.code;
      // Structural only — never read lim.message.
      switch (code) {
        case 'insufficient_context':
          out.add(
            _Cand(
              kind: PlayGuidedFollowUpKind.provideEventContext,
              priorityRank: 1,
              triggers: [
                PlayGuidedFollowUpTrigger(
                  source: PlayGuidedFollowUpTriggerSource.limitation,
                  code: code,
                  priorityRank: 1,
                ),
              ],
            ),
          );
        case 'timeline_unavailable':
          out.add(
            _Cand(
              kind: PlayGuidedFollowUpKind.specifyTimelineScope,
              priorityRank: 2,
              triggers: [
                PlayGuidedFollowUpTrigger(
                  source: PlayGuidedFollowUpTriggerSource.limitation,
                  code: code,
                  priorityRank: 2,
                ),
              ],
            ),
          );
        case 'insights_unavailable':
          out.add(
            _Cand(
              kind: PlayGuidedFollowUpKind.chooseModulesToCompare,
              priorityRank: 3,
              triggers: [
                PlayGuidedFollowUpTrigger(
                  source: PlayGuidedFollowUpTriggerSource.limitation,
                  code: code,
                  priorityRank: 3,
                ),
              ],
            ),
          );
        default:
          break;
      }
    }
    return out;
  }

  List<_Cand> _fromDecisionBrief(PlayDecisionBriefResult result) {
    final brief = result.brief;
    if (brief == null) return const [];
    final out = <_Cand>[];
    final overall = brief.overallCoverage;

    void addUnsupported() {
      out.add(
        _Cand(
          kind: PlayGuidedFollowUpKind.requestSupportingInformation,
          priorityRank: 4,
          triggers: [
            PlayGuidedFollowUpTrigger(
              source: PlayGuidedFollowUpTriggerSource.coverage,
              coverage: PlayDecisionBriefCoverage.unsupported,
              priorityRank: 4,
            ),
          ],
        ),
      );
    }

    void addPartial() {
      out.add(
        _Cand(
          kind: PlayGuidedFollowUpKind.narrowDecisionScope,
          priorityRank: 7,
          triggers: [
            PlayGuidedFollowUpTrigger(
              source: PlayGuidedFollowUpTriggerSource.coverage,
              coverage: PlayDecisionBriefCoverage.partiallySupported,
              priorityRank: 7,
            ),
          ],
        ),
      );
    }

    if (overall == PlayDecisionBriefCoverage.unsupported) {
      addUnsupported();
    } else if (overall == PlayDecisionBriefCoverage.partiallySupported) {
      addPartial();
    }

    for (final section in brief.sections) {
      if (section.kind != PlayDecisionBriefSectionKind.attention &&
          section.kind != PlayDecisionBriefSectionKind.correlations) {
        continue;
      }
      for (final item in section.items) {
        // Structural coverage enum only — never item.title.
        if (item.coverage == PlayDecisionBriefCoverage.unsupported) {
          addUnsupported();
        } else if (item.coverage ==
            PlayDecisionBriefCoverage.partiallySupported) {
          addPartial();
        }
      }
    }
    return out;
  }

  bool _isFullySupported(PlayDecisionBriefResult result) {
    final brief = result.brief;
    if (brief == null) return false;
    if (brief.overallCoverage != PlayDecisionBriefCoverage.supported) {
      return false;
    }
    for (final section in brief.sections) {
      if (section.kind != PlayDecisionBriefSectionKind.attention &&
          section.kind != PlayDecisionBriefSectionKind.correlations) {
        continue;
      }
      for (final item in section.items) {
        if (item.coverage != PlayDecisionBriefCoverage.supported) {
          return false;
        }
      }
    }
    return true;
  }

  List<_Cand> _fromEvidence(
    PlayEvidenceExplorerResult result, {
    required bool otherContextUsable,
  }) {
    final out = <_Cand>[];

    if (result.status == PlayEvidenceExplorerStatus.noEvidence) {
      if (otherContextUsable) {
        out.add(
          _Cand(
            kind: PlayGuidedFollowUpKind.clarifyEvidenceSource,
            priorityRank: 5,
            triggers: [
              const PlayGuidedFollowUpTrigger(
                source: PlayGuidedFollowUpTriggerSource.noEvidence,
                priorityRank: 5,
              ),
            ],
          ),
        );
      }
      return out;
    }

    final bundle = result.bundle;
    if (bundle == null) return out;

    var sawUnavailable = false;
    var sawUnclassified = false;
    for (final item in bundle.allItems) {
      // Structural enums only — never description/claim.
      if (item.evidenceAvailability == PlayEvidenceAvailability.unavailable) {
        sawUnavailable = true;
      }
      if (item.classification == PlayEvidenceClassification.unclassified) {
        sawUnclassified = true;
      }
    }

    if (sawUnavailable) {
      out.add(
        _Cand(
          kind: PlayGuidedFollowUpKind.clarifyEvidenceSource,
          priorityRank: 5,
          triggers: [
            const PlayGuidedFollowUpTrigger(
              source: PlayGuidedFollowUpTriggerSource.evidence,
              availability: PlayEvidenceAvailability.unavailable,
              priorityRank: 5,
            ),
          ],
        ),
      );
    }
    if (sawUnclassified) {
      out.add(
        _Cand(
          kind: PlayGuidedFollowUpKind.requestSupportingInformation,
          priorityRank: 6,
          triggers: [
            const PlayGuidedFollowUpTrigger(
              source: PlayGuidedFollowUpTriggerSource.evidence,
              classification: PlayEvidenceClassification.unclassified,
              priorityRank: 6,
            ),
          ],
        ),
      );
    }
    return out;
  }

  List<_Cand> _mergeByKind(List<_Cand> raw, List<int> collapsed) {
    final byKind = <PlayGuidedFollowUpKind, _Cand>{};
    for (final c in raw) {
      final existing = byKind[c.kind];
      if (existing == null) {
        byKind[c.kind] = c;
        continue;
      }
      collapsed[0]++;
      final mergedTriggers = <PlayGuidedFollowUpTrigger>[
        ...existing.triggers,
        ...c.triggers,
      ];
      // Dedupe identical triggers.
      final unique = <String, PlayGuidedFollowUpTrigger>{};
      for (final t in mergedTriggers) {
        unique.putIfAbsent(t.sortKey, () => t);
      }
      byKind[c.kind] = _Cand(
        kind: c.kind,
        priorityRank: existing.priorityRank < c.priorityRank
            ? existing.priorityRank
            : c.priorityRank,
        triggers: unique.values.toList(),
      );
    }
    return byKind.values.toList();
  }
}

class _Cand {
  const _Cand({
    required this.kind,
    required this.priorityRank,
    required this.triggers,
  });

  final PlayGuidedFollowUpKind kind;
  final int priorityRank;
  final List<PlayGuidedFollowUpTrigger> triggers;
}
