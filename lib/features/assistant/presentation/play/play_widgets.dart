import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../../domain/play_decision_brief/play_decision_brief.dart';
import '../../domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import '../../domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import '../../domain/play_turn_integrity/play_turn_integrity.dart';
import '../../domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import '../../domain/play_model_output_integrity/play_model_output_integrity.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_local_photo/play_local_photo.dart';
import '../../domain/play_local_speech/play_local_speech.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../services/play_local_photo_ingest_service.dart';
import 'play_evidence_route_resolver.dart';
import '../../services/assistant_capabilities.dart';
import '../assistant_shell/widgets/assistant_shell_shared.dart';
import 'play_conversation_controller.dart';
import 'play_conversation_types.dart';
import 'play_view_models.dart';

/// FEATURE-003 — reusable PLAY UI widgets.

class PlayLocalPhotoThumbnail extends StatefulWidget {
  const PlayLocalPhotoThumbnail({
    super.key,
    required this.cacheKey,
    required this.loader,
    this.onLoadFailure,
  });

  /// Stable identity for the attachment being previewed.
  final String? cacheKey;
  final Future<Uint8List?> Function()? loader;
  final VoidCallback? onLoadFailure;

  @override
  State<PlayLocalPhotoThumbnail> createState() =>
      _PlayLocalPhotoThumbnailState();
}

class _PlayLocalPhotoThumbnailState extends State<PlayLocalPhotoThumbnail> {
  bool _failureNotified = false;
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didUpdateWidget(covariant PlayLocalPhotoThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cacheKey != widget.cacheKey) {
      _failureNotified = false;
      _reload();
    }
  }

  void _reload() {
    final loader = widget.loader;
    _future = widget.cacheKey == null || loader == null ? null : loader();
  }

  void _notifyFailureOnce() {
    if (_failureNotified) return;
    _failureNotified = true;
    final callback = widget.onLoadFailure;
    if (callback == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      callback();
    });
  }

  @override
  Widget build(BuildContext context) {
    final future = _future;
    if (future == null) {
      return const SizedBox.shrink();
    }
    return FutureBuilder<Uint8List?>(
      future: future,
      builder: (context, snap) {
        final bytes = snap.data;
        if (bytes == null || bytes.isEmpty) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              width: 96,
              height: 96,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          _notifyFailureOnce();
          return Text(
            PlayLocalPhotoLimits.corruptImagePt,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(
            bytes,
            width: 128,
            height: 128,
            fit: BoxFit.cover,
            errorBuilder: (_, error, stackTrace) {
              _notifyFailureOnce();
              return Text(
                PlayLocalPhotoLimits.corruptImagePt,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class PlayStatusBadge extends StatelessWidget {
  const PlayStatusBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    Color color = AppColors.primary;
    if (label.contains('CRITICAL') || label.contains('ERROR')) {
      color = Colors.redAccent;
    } else if (label.contains('WARNING') || label.contains('ATTENTION')) {
      color = Colors.orangeAccent;
    } else if (label.contains('HEALTHY') || label.contains('OK')) {
      color = Colors.greenAccent;
    }
    return Chip(
      label: Text(label, style: AppTextStyles.bodyMedium),
      backgroundColor: color.withValues(alpha: 0.2),
      side: BorderSide(color: color),
    );
  }
}

class PlayConfidenceBadge extends StatelessWidget {
  const PlayConfidenceBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Chip(label: Text(label, style: AppTextStyles.bodyMedium)),
    );
  }
}

class PlaySectionCard extends StatelessWidget {
  const PlaySectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: AppTextStyles.titleSmall)),
              ?trailing,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class PlayMessageBubble extends StatelessWidget {
  const PlayMessageBubble({
    super.key,
    required this.message,
    this.onEvidencePanelViewed,
    this.onEvidenceItemExpanded,
    this.resolveEvidenceLink,
    this.onLinkCoveragePanelViewed,
    this.onLinkCoverageSourceOpened,
    this.onDecisionBriefViewed,
    this.onDecisionBriefItemExpanded,
    this.onGuidedFollowUpsViewed,
    this.onGuidedFollowUpSelected,
    this.guidedFollowUpsEnabled = true,
    this.onTurnIntegrityPanelViewed,
    this.aiConsentEnabled = false,
    this.onReviewAiConsent,
    this.authorizedLocalDebugEnabled = false,
    this.modelOutputIntegrityEnabled = false,
    this.modelOutputIntegrityDebugEnabled = false,
    this.loadLocalPhotoThumbnail,
    this.onLocalPhotoPreviewFailure,
  });

  final PlayMessageViewModel message;
  final VoidCallback? onEvidencePanelViewed;
  final VoidCallback? onEvidenceItemExpanded;
  final String? Function({
    required String messageId,
    required String evidenceItemId,
    PlayEvidenceLinkIntent? intent,
  })?
  resolveEvidenceLink;
  final ValueChanged<String>? onLinkCoveragePanelViewed;
  final void Function({
    required String messageId,
    required String sourceLinkId,
  })?
  onLinkCoverageSourceOpened;
  final VoidCallback? onDecisionBriefViewed;
  final VoidCallback? onDecisionBriefItemExpanded;
  final ValueChanged<String>? onGuidedFollowUpsViewed;
  final ValueChanged<PlayGuidedFollowUpSelection>? onGuidedFollowUpSelected;
  final bool guidedFollowUpsEnabled;
  final ValueChanged<String>? onTurnIntegrityPanelViewed;
  final bool aiConsentEnabled;
  final void Function(String messageId)? onReviewAiConsent;
  final bool authorizedLocalDebugEnabled;
  final bool modelOutputIntegrityEnabled;
  final bool modelOutputIntegrityDebugEnabled;

  /// Loads sanitized thumbnail bytes only — never the original image.
  final Future<Uint8List?> Function(String messageId)? loadLocalPhotoThumbnail;
  final VoidCallback? onLocalPhotoPreviewFailure;

  @override
  Widget build(BuildContext context) {
    final align = message.isUser ? Alignment.centerRight : Alignment.centerLeft;
    final bg = switch (message.role) {
      PlayMessageRole.user => AppColors.primary.withValues(alpha: 0.15),
      PlayMessageRole.error => Colors.red.withValues(alpha: 0.12),
      PlayMessageRole.system => AppColors.surfaceVariant,
      PlayMessageRole.confirmation => Colors.amber.withValues(alpha: 0.12),
      PlayMessageRole.play => AppColors.surfaceVariant,
    };
    return Align(
      alignment: align,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(maxWidth: 560),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Semantics(
          label: '${message.role.labelPt}: ${message.text}',
          child: SelectionArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (message.localPhotoAttachment != null) ...[
                  PlayLocalPhotoThumbnail(
                    cacheKey: message.localPhotoAttachment!.attachmentId,
                    loader: loadLocalPhotoThumbnail == null
                        ? null
                        : () => loadLocalPhotoThumbnail!(message.id),
                    onLoadFailure: onLocalPhotoPreviewFailure,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    PlayLocalPhotoLimits.userDisclaimerPt,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                  if (message.text.trim().isNotEmpty) const SizedBox(height: 8),
                ],
                if (message.text.trim().isNotEmpty)
                  Text(message.text, style: AppTextStyles.bodyMedium),
                if (message.hasFollowUpContinuationMarker) ...[
                  const SizedBox(height: 6),
                  const PlayFollowUpContinuationMarker(),
                ],
                if (message.confidenceLabel != null) ...[
                  const SizedBox(height: 6),
                  PlayConfidenceBadge(label: message.confidenceLabel!),
                ],
                if (message.limitation != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Limitação: ${message.limitation}',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
                if (message.hasEvidencePanel) ...[
                  const SizedBox(height: 8),
                  PlayEvidenceExplorerPanel(
                    result: message.evidenceExplorer!,
                    onPanelViewed: onEvidencePanelViewed,
                    onItemExpanded: onEvidenceItemExpanded,
                    resolveLink: resolveEvidenceLink,
                  ),
                ],
                if (message.hasEvidenceLinkCoveragePanel) ...[
                  const SizedBox(height: 8),
                  PlayEvidenceLinkCoveragePanel(
                    messageId: message.id,
                    result: message.evidenceLinkCoverage!,
                    onPanelViewed: onLinkCoveragePanelViewed == null
                        ? null
                        : () => onLinkCoveragePanelViewed!(message.id),
                    onSourceOpened: onLinkCoverageSourceOpened,
                  ),
                ],
                if (message.hasDecisionBriefPanel) ...[
                  const SizedBox(height: 8),
                  PlayDecisionBriefPanel(
                    result: message.decisionBrief!,
                    onPanelViewed: onDecisionBriefViewed,
                    onItemExpanded: onDecisionBriefItemExpanded,
                  ),
                ],
                if (message.hasGuidedFollowUpsChips) ...[
                  const SizedBox(height: 8),
                  PlayGuidedFollowUpsChips(
                    messageId: message.id,
                    result: message.guidedFollowUps!,
                    enabled: guidedFollowUpsEnabled,
                    onViewed: onGuidedFollowUpsViewed,
                    onSelected: onGuidedFollowUpSelected,
                  ),
                ],
                if (message.hasTurnIntegrityIndicator) ...[
                  const SizedBox(height: 8),
                  PlayTurnIntegrityIndicator(
                    messageId: message.id,
                    result: message.turnIntegrity!,
                    onPanelViewed: onTurnIntegrityPanelViewed,
                  ),
                ],
                if (aiConsentEnabled && message.aiConsent != null) ...[
                  const SizedBox(height: 8),
                  PlayAiConsentReviewButton(
                    messageId: message.id,
                    model: PlayAiConsentViewModel.fromResult(
                      message.aiConsent,
                      enabled: true,
                    ),
                    onPressed: onReviewAiConsent == null
                        ? null
                        : () => onReviewAiConsent!(message.id),
                  ),
                ],
                if (message.authorizedLocalExecution != null) ...[
                  const SizedBox(height: 8),
                  PlayAuthorizedLocalExecutionOutputPanel(
                    result: message.authorizedLocalExecution,
                    integrity: message.modelOutputIntegrity,
                    integrityCapEnabled: modelOutputIntegrityEnabled,
                  ),
                ],
                if (authorizedLocalDebugEnabled) ...[
                  const SizedBox(height: 8),
                  PlayAuthorizedLocalExecutionDebugPanel(
                    model:
                        PlayAuthorizedLocalExecutionDebugViewModel.fromResult(
                          message.authorizedLocalExecution,
                          enabled: true,
                        ),
                  ),
                ],
                if (modelOutputIntegrityDebugEnabled) ...[
                  const SizedBox(height: 8),
                  PlayModelOutputIntegrityDebugPanel(
                    model: PlayModelOutputIntegrityDebugViewModel.fromResult(
                      message.modelOutputIntegrity,
                      enabled: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// FEATURE-019 — expandable source-links panel bound to one PLAY message.
class PlayEvidenceLinkCoveragePanel extends StatefulWidget {
  const PlayEvidenceLinkCoveragePanel({
    super.key,
    required this.messageId,
    required this.result,
    this.onPanelViewed,
    this.onSourceOpened,
    this.routeResolver = const PlayEvidenceRouteResolver(),
  });

  final String messageId;
  final PlayEvidenceLinkCoverageResult result;
  final VoidCallback? onPanelViewed;

  /// Called only from Abrir origem onPressed (never during build/expand).
  final void Function({
    required String messageId,
    required String sourceLinkId,
  })?
  onSourceOpened;
  final PlayEvidenceRouteResolver routeResolver;

  @override
  State<PlayEvidenceLinkCoveragePanel> createState() =>
      _PlayEvidenceLinkCoveragePanelState();
}

class _PlayEvidenceLinkCoveragePanelState
    extends State<PlayEvidenceLinkCoveragePanel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final coverage = widget.result.coverage;
    final count = coverage?.associationCount ?? 0;
    final chipLabel = 'Fontes consultadas ($count)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: chipLabel,
          child: ActionChip(
            label: Text(chipLabel),
            onPressed: () {
              setState(() => _expanded = !_expanded);
              if (_expanded) widget.onPanelViewed?.call();
            },
          ),
        ),
        if (_expanded && coverage != null) ...[
          const SizedBox(height: 8),
          for (final assoc in coverage.associations)
            _PlayEvidenceLinkCoverageTile(
              association: assoc,
              // Pure route peek — no counters during build/expand.
              route: widget.routeResolver.resolve(assoc.sourceLink.intent),
              onOpen: widget.onSourceOpened == null
                  ? null
                  : () => widget.onSourceOpened!(
                      messageId: widget.messageId,
                      sourceLinkId: assoc.sourceLink.id,
                    ),
            ),
        ],
      ],
    );
  }
}

class _PlayEvidenceLinkCoverageTile extends StatelessWidget {
  const _PlayEvidenceLinkCoverageTile({
    required this.association,
    required this.route,
    this.onOpen,
  });

  final PlayEvidenceLinkAssociation association;
  final String? route;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final link = association.sourceLink;
    final badge = association.associationKind.badgeLabelPt;
    final isExact =
        association.associationKind ==
        PlayEvidenceLinkAssociationKind.exactEvidenceMatch;
    final semanticsLabel = isExact
        ? '${link.kindLabelPt}. $badge. Itens: ${association.evidenceItemIds.length}'
        : '${link.kindLabelPt}. $badge. Não comprova a alegação.';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        label: semanticsLabel,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  link.kindLabelPt,
                  style: AppTextStyles.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Chip(label: Text(badge), visualDensity: VisualDensity.compact),
              ],
            ),
            if (!isExact)
              Text(
                'Fonte consultada — não comprova a alegação.',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.secondaryText,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            if (isExact)
              Text(
                'Associada a ${association.evidenceItemIds.length} evidência(s).',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.secondaryText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            Semantics(
              button: true,
              label: 'Abrir origem',
              child: route != null
                  ? TextButton(
                      onPressed: () {
                        onOpen?.call();
                        context.go(route!);
                      },
                      child: const Text('Abrir origem'),
                    )
                  : Text(
                      'Sem navegação',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// FEATURE-015 — expandable evidence panel bound to one PLAY message.
class PlayEvidenceExplorerPanel extends StatefulWidget {
  const PlayEvidenceExplorerPanel({
    super.key,
    required this.result,
    this.onPanelViewed,
    this.onItemExpanded,
    this.resolveLink,
    this.routeResolver = const PlayEvidenceRouteResolver(),
  });

  final PlayEvidenceExplorerResult result;
  final VoidCallback? onPanelViewed;
  final VoidCallback? onItemExpanded;

  /// Presentation resolve hook (counts valid routes when provided).
  final String? Function({
    required String messageId,
    required String evidenceItemId,
    PlayEvidenceLinkIntent? intent,
  })?
  resolveLink;
  final PlayEvidenceRouteResolver routeResolver;

  @override
  State<PlayEvidenceExplorerPanel> createState() =>
      _PlayEvidenceExplorerPanelState();
}

class _PlayEvidenceExplorerPanelState extends State<PlayEvidenceExplorerPanel> {
  bool _expanded = false;
  final Set<String> _expandedItems = {};

  @override
  Widget build(BuildContext context) {
    final bundle = widget.result.bundle;
    final count = bundle?.itemCount ?? 0;
    final chipLabel = 'Ver evidências ($count)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: chipLabel,
          child: ActionChip(
            label: Text(chipLabel),
            onPressed: () {
              setState(() => _expanded = !_expanded);
              if (_expanded) widget.onPanelViewed?.call();
            },
          ),
        ),
        if (_expanded && bundle != null) ...[
          const SizedBox(height: 8),
          for (final group in bundle.groups) ...[
            Text(
              group.title,
              style: AppTextStyles.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            for (final item in group.items)
              _PlayEvidenceItemTile(
                item: item,
                expanded: _expandedItems.contains(item.id),
                route: widget.resolveLink != null
                    ? widget.resolveLink!(
                        messageId: bundle.messageId,
                        evidenceItemId: item.id,
                        intent: item.link.intent,
                      )
                    : widget.routeResolver.resolve(item.link.intent),
                onToggle: () {
                  setState(() {
                    if (_expandedItems.contains(item.id)) {
                      _expandedItems.remove(item.id);
                    } else {
                      _expandedItems.add(item.id);
                      widget.onItemExpanded?.call();
                    }
                  });
                },
              ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _PlayEvidenceItemTile extends StatelessWidget {
  const _PlayEvidenceItemTile({
    required this.item,
    required this.expanded,
    required this.route,
    required this.onToggle,
  });

  final PlayEvidenceItem item;
  final bool expanded;
  final String? route;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final unavailable =
        item.evidenceAvailability == PlayEvidenceAvailability.unavailable;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (item.classification.badgeLabelPt != null)
                Chip(
                  label: Text(item.classification.badgeLabelPt!),
                  visualDensity: VisualDensity.compact,
                ),
              if (unavailable)
                Chip(
                  label: const Text('Origem indisponível'),
                  visualDensity: VisualDensity.compact,
                ),
              Semantics(
                button: true,
                label: expanded ? 'Recolher evidência' : 'Expandir evidência',
                child: TextButton(
                  onPressed: onToggle,
                  child: Text(expanded ? 'Recolher' : 'Detalhes'),
                ),
              ),
            ],
          ),
          Text(
            item.description,
            style: AppTextStyles.bodyMedium,
            maxLines: expanded ? 12 : 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (expanded) ...[
            const SizedBox(height: 4),
            Text(
              item.source.label,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.secondaryText,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (route != null)
              TextButton(
                onPressed: () => context.go(route!),
                child: const Text('Abrir origem'),
              )
            else
              Text(
                'Sem navegação',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.secondaryText,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// FEATURE-016 — expandable Decision Brief panel bound to one PLAY message.
class PlayDecisionBriefPanel extends StatefulWidget {
  const PlayDecisionBriefPanel({
    super.key,
    required this.result,
    this.onPanelViewed,
    this.onItemExpanded,
  });

  final PlayDecisionBriefResult result;
  final VoidCallback? onPanelViewed;
  final VoidCallback? onItemExpanded;

  @override
  State<PlayDecisionBriefPanel> createState() => _PlayDecisionBriefPanelState();
}

class _PlayDecisionBriefPanelState extends State<PlayDecisionBriefPanel> {
  bool _expanded = false;
  final Set<String> _expandedItems = {};

  @override
  Widget build(BuildContext context) {
    final brief = widget.result.brief;
    final count = brief?.itemCount ?? 0;
    final chipLabel = 'Ver brief decisório ($count)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: chipLabel,
          child: ActionChip(
            label: Text(chipLabel),
            onPressed: () {
              setState(() => _expanded = !_expanded);
              if (_expanded) widget.onPanelViewed?.call();
            },
          ),
        ),
        if (_expanded && brief != null) ...[
          const SizedBox(height: 8),
          for (final section in brief.sections) ...[
            Text(
              section.title,
              style: AppTextStyles.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            if (section.kind == PlayDecisionBriefSectionKind.evidenceCoverage)
              _PlayDecisionBriefCoverageTile(summary: brief.coverageSummary)
            else
              for (final item in section.items)
                _PlayDecisionBriefItemTile(
                  item: item,
                  expanded: _expandedItems.contains(item.id),
                  onToggle: () {
                    setState(() {
                      if (_expandedItems.contains(item.id)) {
                        _expandedItems.remove(item.id);
                      } else {
                        _expandedItems.add(item.id);
                        widget.onItemExpanded?.call();
                      }
                    });
                  },
                ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _PlayDecisionBriefCoverageTile extends StatelessWidget {
  const _PlayDecisionBriefCoverageTile({required this.summary});

  final PlayDecisionBriefCoverageSummary summary;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            summary.overall.labelPt,
            style: AppTextStyles.bodyMedium,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            'Evidências: ${summary.evidenceItemCount} · '
            'Disponíveis: ${summary.availableCount} · '
            'Indisponíveis: ${summary.unavailableCount} · '
            'Não classificadas: ${summary.unclassifiedCount}',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _PlayDecisionBriefItemTile extends StatelessWidget {
  const _PlayDecisionBriefItemTile({
    required this.item,
    required this.expanded,
    required this.onToggle,
  });

  final PlayDecisionBriefItem item;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: item.title,
            child: InkWell(
              onTap: onToggle,
              child: Row(
                children: [
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: AppColors.secondaryText,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      item.title,
                      style: AppTextStyles.bodyMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Padding(
              padding: const EdgeInsets.only(left: 22, top: 2),
              child: Text(
                item.coverage.labelPt,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.secondaryText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (item.evidenceRefs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(left: 22, top: 2),
                child: Text(
                  'Refs: ${item.evidenceRefs.length}',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.secondaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class PlayDecisionBriefDebugPanel extends StatelessWidget {
  const PlayDecisionBriefDebugPanel({super.key, required this.model});

  final PlayDecisionBriefDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayDecisionBriefDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty && model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Decision Brief Debug',
        child: Text(
          'Nenhum brief decisório disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Decision Brief Debug',
      trailing: PlayStatusBadge(label: '${model.itemCount} itens'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.statusLabel != null) ...[
            const Text('Status', style: AppTextStyles.titleSmall),
            Text(model.statusLabel!),
            const SizedBox(height: 8),
          ],
          if (model.messageId != null) ...[
            const Text('Mensagem', style: AppTextStyles.titleSmall),
            Text(
              model.messageId!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
          ],
          Text('Seções: ${model.sectionCount}'),
          Text('Itens semânticos: ${model.itemCount}'),
          Text('Evidence refs: ${model.evidenceRefCount}'),
          if (model.overallCoverage != null)
            Text('Coverage: ${model.overallCoverage}'),
        ],
      ),
    );
  }
}

/// FEATURE-017 — catalog chips bound to one PLAY message (fill composer only).
class PlayGuidedFollowUpsChips extends StatefulWidget {
  const PlayGuidedFollowUpsChips({
    super.key,
    required this.messageId,
    required this.result,
    this.enabled = true,
    this.onViewed,
    this.onSelected,
  });

  final String messageId;
  final PlayGuidedFollowUpsResult result;
  final bool enabled;
  final ValueChanged<String>? onViewed;
  final ValueChanged<PlayGuidedFollowUpSelection>? onSelected;

  @override
  State<PlayGuidedFollowUpsChips> createState() =>
      _PlayGuidedFollowUpsChipsState();
}

class _PlayGuidedFollowUpsChipsState extends State<PlayGuidedFollowUpsChips> {
  String? _viewReportedMessageId;

  /// Fail-closed alignment: set + every item must match [widget.messageId].
  /// Never silently rewrite IDs.
  bool get _isAligned {
    if (!widget.result.hasChips) return false;
    final set = widget.result.followUps;
    if (set == null) return false;
    if (set.messageId != widget.messageId) return false;
    for (final item in set.items) {
      if (item.messageId != widget.messageId) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _scheduleViewedIfNeeded();
  }

  @override
  void didUpdateWidget(covariant PlayGuidedFollowUpsChips oldWidget) {
    super.didUpdateWidget(oldWidget);
    final messageChanged = oldWidget.messageId != widget.messageId;
    final chipsAppeared = !oldWidget.result.hasChips && widget.result.hasChips;
    if (messageChanged || chipsAppeared) {
      if (messageChanged) {
        _viewReportedMessageId = null;
      }
      _scheduleViewedIfNeeded();
    }
  }

  void _scheduleViewedIfNeeded() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_isAligned) return;
      if (_viewReportedMessageId == widget.messageId) return;
      _viewReportedMessageId = widget.messageId;
      widget.onViewed?.call(widget.messageId);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isAligned) return const SizedBox.shrink();
    final set = widget.result.followUps!;
    return Semantics(
      label: 'Perguntas guiadas',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final item in set.items)
            Semantics(
              button: true,
              enabled: widget.enabled,
              label: item.text,
              child: ActionChip(
                key: ValueKey(item.id),
                label: Text(
                  item.text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onPressed: widget.enabled
                    ? () {
                        // Re-check fail-closed at selection time.
                        if (!_isAligned || item.messageId != widget.messageId) {
                          return;
                        }
                        widget.onSelected?.call(
                          PlayGuidedFollowUpSelection(
                            messageId: widget.messageId,
                            followUpId: item.id,
                            text: item.text,
                          ),
                        );
                      }
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// FEATURE-018 — discrete marker on messages with attached continuity.
class PlayFollowUpContinuationMarker extends StatelessWidget {
  const PlayFollowUpContinuationMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Continuação de pergunta guiada',
      child: Text(
        'Continuação de pergunta guiada',
        style: AppTextStyles.bodyMedium.copyWith(
          color: AppColors.secondaryText,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

/// FEATURE-018 — continuity banner above composer (armed / inFlight / restored).
class PlayFollowUpContinuityBanner extends StatelessWidget {
  const PlayFollowUpContinuityBanner({
    super.key,
    required this.anchor,
    required this.phase,
    required this.onCancel,
    this.cancelEnabled = true,
  });

  final PlayFollowUpAnchor anchor;
  final PlayFollowUpAnchorPhase phase;
  final VoidCallback onCancel;
  final bool cancelEnabled;

  @override
  Widget build(BuildContext context) {
    final inFlight = phase == PlayFollowUpAnchorPhase.inFlight;
    final title = inFlight
        ? 'Continuando pergunta guiada…'
        : phase == PlayFollowUpAnchorPhase.restoredAfterFailure
        ? 'Associação restaurada após falha'
        : 'Pergunta guiada associada';
    return Semantics(
      label: title,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    anchor.text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Tooltip(
              message: 'Remover associação',
              child: TextButton(
                onPressed: cancelEnabled ? onCancel : null,
                child: const Text('Remover associação'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PlayFollowUpContinuityDebugPanel extends StatelessWidget {
  const PlayFollowUpContinuityDebugPanel({super.key, required this.model});

  final PlayFollowUpContinuityDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayFollowUpContinuityDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty && model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Follow-up Continuity Debug',
        child: Text(
          'Nenhuma continuidade de follow-up.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Follow-up Continuity Debug',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.statusLabel != null) Text('Status: ${model.statusLabel}'),
          Text('Armado: ${model.armed}'),
          if (model.kindLabel != null) Text('Kind: ${model.kindLabel}'),
          Text('Triggers: ${model.triggerCount}'),
          Text('Attached: ${model.attached}'),
          Text('Stale: ${model.stale}'),
          Text('Mismatched: ${model.mismatched}'),
          Text('Fallbacks: ${model.fallbacks}'),
        ],
      ),
    );
  }
}

class PlayGuidedFollowUpsDebugPanel extends StatelessWidget {
  const PlayGuidedFollowUpsDebugPanel({super.key, required this.model});

  final PlayGuidedFollowUpsDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayGuidedFollowUpsDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty && model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Guided Follow-ups Debug',
        child: Text(
          'Nenhum follow-up guiado disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Guided Follow-ups Debug',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.statusLabel != null) Text('Status: ${model.statusLabel}'),
          Text('Itens: ${model.itemCount}'),
          Text('Duplicatas colapsadas: ${model.duplicatesCollapsed}'),
          Text('Limitado: ${model.limited}'),
          Text('Vazio: ${model.empty}'),
        ],
      ),
    );
  }
}

/// FEATURE-020 — expandable structural integrity indicator for one PLAY message.
class PlayTurnIntegrityIndicator extends StatefulWidget {
  const PlayTurnIntegrityIndicator({
    super.key,
    required this.messageId,
    required this.result,
    this.onPanelViewed,
  });

  final String messageId;
  final PlayTurnIntegrityResult result;
  final ValueChanged<String>? onPanelViewed;

  @override
  State<PlayTurnIntegrityIndicator> createState() =>
      _PlayTurnIntegrityIndicatorState();
}

class _PlayTurnIntegrityIndicatorState
    extends State<PlayTurnIntegrityIndicator> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final status = widget.result.status;
    final label = status.indicatorLabelPt;
    if (label.isEmpty) return const SizedBox.shrink();
    final expandable = widget.result.hasExpandablePanel;
    final tooltip = PlayTurnIntegrityStatus.semanticLimitTooltipPt;

    final labelWidget = Text(
      label,
      overflow: TextOverflow.ellipsis,
      maxLines: 1,
    );
    final chip = Semantics(
      label: label,
      button: expandable,
      child: expandable
          ? ActionChip(
              label: labelWidget,
              onPressed: () {
                final opening = !_expanded;
                setState(() => _expanded = !_expanded);
                if (opening) {
                  widget.onPanelViewed?.call(widget.messageId);
                }
              },
            )
          : Chip(label: labelWidget),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Tooltip(message: tooltip, child: chip),
        if (_expanded && expandable) ...[
          const SizedBox(height: 6),
          ...?widget.result.report?.issues.map(
            (issue) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Semantics(
                label: issue.labelPt,
                child: Text(
                  '${issue.severity == PlayTurnIntegritySeverity.error ? 'Erro' : 'Aviso'}: ${issue.labelPt}',
                  style: AppTextStyles.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// FEATURE-021 — debug-only panel (no full entry text; no transmission CTA).
class PlayGroundedContextPackDebugPanel extends StatelessWidget {
  const PlayGroundedContextPackDebugPanel({super.key, required this.model});

  final PlayGroundedContextPackDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayGroundedContextPackDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Grounded Context Pack Debug',
        child: Text(
          'Nenhum pacote grounded disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Grounded Context Pack Debug',
      trailing: PlayStatusBadge(label: '${model.entryCount} entries'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Status: ${model.statusLabel}'),
          Text(
            'Entries: ${model.entryCount} · Sources: ${model.sourceCount} · '
            'Scalars: ${model.totalScalars}',
          ),
          Text(
            'Trunc entries: ${model.truncatedEntries} · '
            'Budget cuts: ${model.truncatedByBudget}',
          ),
          Text(
            'Continuity rejected: ${model.continuityRejected} · '
            'Material sanitizations: ${model.materialSanitizations}',
          ),
          Text('Sources excluded by budget: ${model.sourcesExcludedByBudget}'),
          Text(
            'externalTransmissionAllowed: ${model.externalTransmissionAllowed}',
          ),
          Text(
            'policyVersion: ${model.policyVersion} · '
            'budgetVersion: ${model.budgetVersion}',
          ),
        ],
      ),
    );
  }
}

/// FEATURE-022 — CTA per PLAY message (functional; not debug-gated).
class PlayAiConsentReviewButton extends StatelessWidget {
  const PlayAiConsentReviewButton({
    super.key,
    required this.messageId,
    required this.model,
    this.onPressed,
  });

  final String messageId;
  final PlayAiConsentViewModel model;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) return const SizedBox.shrink();
    return Semantics(
      button: true,
      label: 'Revisar uso de IA',
      child: TextButton(
        onPressed: onPressed,
        child: const Text('Revisar uso de IA'),
      ),
    );
  }
}

/// FEATURE-022 — transparency dialog (no provider call / no auto-send).
class PlayAiConsentTransparencyDialog extends StatelessWidget {
  const PlayAiConsentTransparencyDialog({
    super.key,
    required this.model,
    this.onDeny,
    this.onAuthorizeOnce,
    this.onRevoke,
    this.onPrepareRequest,
    this.onExecuteLocalModel,
  });

  final PlayAiConsentViewModel model;
  final VoidCallback? onDeny;
  final VoidCallback? onAuthorizeOnce;
  final VoidCallback? onRevoke;
  final VoidCallback? onPrepareRequest;
  final VoidCallback? onExecuteLocalModel;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Como o PLAY usará IA'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Semantics(
            label: 'Como o PLAY usará IA',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  model.isExternal
                      ? 'Processamento: externo'
                      : 'Processamento: local',
                  style: AppTextStyles.bodyMedium,
                ),
                if (model.providerLabel != null)
                  Text('Provedor: ${model.providerLabel}'),
                if (model.modelLabel != null)
                  Text('Modelo: ${model.modelLabel}'),
                if (model.processorLabel != null)
                  Text('Processador: ${model.processorLabel}'),
                if (model.regionLabel != null)
                  Text('Região: ${model.regionLabel}'),
                if (model.retentionLabel != null)
                  Text('Retenção: ${model.retentionLabel}'),
                if (model.trainingLabel != null)
                  Text('Treinamento: ${model.trainingLabel}'),
                Text(
                  'Categorias/quantidades: ${model.entryCount} entradas, '
                  '${model.sourceCount} fontes',
                ),
                if (model.blockReason != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    model.blockReason!,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                ...model.transparencyLines.map(
                  (line) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(line, style: AppTextStyles.bodyMedium),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Nenhum dado será enviado nesta etapa.'),
                const Text('A autorização vale para um único uso futuro.'),
                if (model.showPreparedBanner) ...[
                  const SizedBox(height: 8),
                  Text(
                    PlayAiConsentViewModel.preparedBannerLabelPt,
                    style: AppTextStyles.bodyMedium,
                  ),
                ],
                if (model.canExecuteLocalModel) ...[
                  const SizedBox(height: 8),
                  Text(
                    PlayAiConsentViewModel.deterministicLocalWarningLabelPt,
                    style: AppTextStyles.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (model.canDeny)
          TextButton(
            onPressed: () {
              onDeny?.call();
              Navigator.of(context).pop();
            },
            child: const Text('Não autorizar'),
          ),
        if (model.canRevoke)
          TextButton(
            onPressed: () {
              onRevoke?.call();
              Navigator.of(context).pop();
            },
            child: const Text('Revogar autorização'),
          ),
        if (model.canPrepareRequest)
          TextButton(
            onPressed: () {
              onPrepareRequest?.call();
            },
            child: const Text('Preparar solicitação de IA'),
          ),
        if (model.canExecuteLocalModel)
          FilledButton(
            onPressed: model.isExecutingLocalModel
                ? null
                : () {
                    onExecuteLocalModel?.call();
                  },
            child: Text(
              model.isExecutingLocalModel
                  ? PlayAiConsentViewModel.executingLocalLabelPt
                  : PlayAiConsentViewModel.executeLocalLabelPt,
            ),
          ),
        if (!model.canRevoke)
          TextButton(
            onPressed: model.canAuthorize
                ? () {
                    onAuthorizeOnce?.call();
                    Navigator.of(context).pop();
                  }
                : null,
            child: const Text('Autorizar uma vez'),
          ),
      ],
    );
  }
}

class PlayAiConsentDebugPanel extends StatelessWidget {
  const PlayAiConsentDebugPanel({super.key, required this.model});

  final PlayAiConsentDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayAiConsentDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY AI Consent Debug',
        child: Text(
          'Nenhum disclosure de IA disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY AI Consent Debug',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Status: ${model.statusLabel}'),
          Text('disclosureId: ${model.disclosureId ?? '-'}'),
          Text('destinationId: ${model.destinationId ?? '-'}'),
          Text('packId: ${model.packId ?? '-'}'),
          Text('generation: ${model.generation}'),
          Text('remainingUses: ${model.remainingUses}'),
          Text(
            'policyVersion: ${model.policyVersion} · '
            'budgetVersion: ${model.budgetVersion}',
          ),
          const Text('causesTransmission: false'),
          const Text('invokesProvider: false'),
        ],
      ),
    );
  }
}

class PlayConsentedRequestDebugPanel extends StatelessWidget {
  const PlayConsentedRequestDebugPanel({super.key, required this.model});

  final PlayConsentedRequestDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayConsentedRequestEnvelopeDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.statusLabel == null && model.leaseId == null) {
      return const PlaySectionCard(
        title: 'PLAY Consented Request Debug',
        child: Text(
          'Nenhuma solicitação preparada.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Consented Request Debug',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Status: ${model.statusLabel ?? '-'}'),
          Text('leaseId: ${model.leaseId ?? '-'}'),
          Text('envelopeId: ${model.envelopeId ?? '-'}'),
          Text('packId: ${model.packId ?? '-'}'),
          Text('receiptId: ${model.receiptId ?? '-'}'),
          Text(
            'requestPolicyVersion: ${model.requestPolicyVersion} · '
            'instructionCatalogVersion: ${model.instructionCatalogVersion}',
          ),
          Text('segmentCount: ${model.segmentCount}'),
          Text('entryCount: ${model.entryCount}'),
          Text('totalScalarCount: ${model.totalScalarCount}'),
          Text('hasLimitations: ${model.hasLimitations}'),
          const Text('causesTransmission: false'),
          const Text('invokesProvider: false'),
          const Text('consumesConsent: false'),
          const Text('persistsEnvelope: false'),
        ],
      ),
    );
  }
}

class PlayTurnIntegrityDebugPanel extends StatelessWidget {
  const PlayTurnIntegrityDebugPanel({super.key, required this.model});

  final PlayTurnIntegrityDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayTurnIntegrityDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Turn Integrity Debug',
        child: Text(
          'Nenhuma verificação de integridade disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Turn Integrity Debug',
      trailing: PlayStatusBadge(label: '${model.issueCount} issues'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Status: ${model.statusLabel}'),
          Text('Erros: ${model.errorCount} · Avisos: ${model.warningCount}'),
          Text(
            'Built: ${model.reportsBuilt} · Consistent: ${model.consistent} · '
            'Limited: ${model.limited} · Inconsistent: ${model.inconsistent}',
          ),
          Text('Fallbacks: ${model.fallbacks}'),
        ],
      ),
    );
  }
}

class PlayEvidenceLinkCoverageDebugPanel extends StatelessWidget {
  const PlayEvidenceLinkCoverageDebugPanel({super.key, required this.model});

  final PlayEvidenceLinkCoverageDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayEvidenceLinkCoverageDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty && model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Evidence Link Coverage Debug',
        child: Text(
          'Nenhuma cobertura de fontes disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Evidence Link Coverage Debug',
      trailing: PlayStatusBadge(label: '${model.associationCount} links'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.statusLabel != null) ...[
            const Text('Status', style: AppTextStyles.titleSmall),
            Text(model.statusLabel!),
            const SizedBox(height: 8),
          ],
          Text('Aceitas: ${model.accepted} · Rejeitadas: ${model.rejected}'),
          Text(
            'Exact: ${model.exactCount} · Consulted: ${model.consultedCount}',
          ),
        ],
      ),
    );
  }
}

class PlayEvidenceExplorerDebugPanel extends StatelessWidget {
  const PlayEvidenceExplorerDebugPanel({super.key, required this.model});

  final PlayEvidenceExplorerDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayEvidenceExplorerDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty && model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Evidence Explorer Debug',
        child: Text(
          'Nenhum bundle de evidências disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Evidence Explorer Debug',
      trailing: PlayStatusBadge(label: '${model.itemCount} itens'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.statusLabel != null) ...[
            const Text('Status', style: AppTextStyles.titleSmall),
            Text(model.statusLabel!),
            const SizedBox(height: 8),
          ],
          if (model.messageId != null) ...[
            const Text('Mensagem', style: AppTextStyles.titleSmall),
            Text(
              model.messageId!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
          ],
          if (model.bundleId != null) ...[
            const Text('Bundle', style: AppTextStyles.titleSmall),
            Text(model.bundleId!, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
          ],
          Text('Grupos: ${model.groupCount}'),
          Text('Itens: ${model.itemCount}'),
          Text('Links: ${model.linkIntentCount}'),
          Text('Indisponíveis: ${model.unavailableSourceCount}'),
          Text('Duplicatas colapsadas: ${model.duplicateEvidenceCollapsed}'),
        ],
      ),
    );
  }
}

class PlayComposer extends StatelessWidget {
  const PlayComposer({
    super.key,
    required this.controller,
    required this.onSend,
    this.focusNode,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final VoidCallback onSend;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.enter): onSend},
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Digite uma mensagem para o PLAY…',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.send,
              onSubmitted: enabled ? (_) => onSend() : null,
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: enabled ? 'Enviar' : 'Envio desabilitado',
            child: IconButton(
              onPressed: enabled ? onSend : null,
              icon: Icon(
                Icons.send,
                color: enabled ? AppColors.primary : AppColors.secondaryText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PlayEmptyState extends StatelessWidget {
  const PlayEmptyState({super.key, required this.onSuggestion});

  final ValueChanged<String> onSuggestion;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      PlayConversationController.emptyGreeting,
                      style: AppTextStyles.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final s in PlayConversationController.suggestions)
                          ActionChip(
                            label: Text(s),
                            onPressed: () => onSuggestion(s),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class PlayLoadingIndicator extends StatelessWidget {
  const PlayLoadingIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 8),
          Text('PLAY processando…', style: AppTextStyles.bodyMedium),
        ],
      ),
    );
  }
}

class PlayErrorView extends StatelessWidget {
  const PlayErrorView({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        message,
        style: AppTextStyles.bodyMedium.copyWith(color: Colors.redAccent),
      ),
    );
  }
}

class PlayOperationalOverview extends StatelessWidget {
  const PlayOperationalOverview({super.key, required this.model});

  final PlayOperationalStateViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canOperationalIntelligence',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Operational Intelligence',
        child: Text(
          'Nenhum snapshot operacional ainda. Envie uma mensagem consultiva.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Operational Intelligence',
      trailing: PlayStatusBadge(label: model.overallStatus ?? '—'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.headline != null) Text(model.headline!),
          Text('Workflow: ${model.workflowHealth}'),
          Text('Sessão: ${model.sessionHealth}'),
          Text('Risco: ${model.riskLevel}'),
          Text('Pendências: ${model.pendingActions}'),
          Text('Críticos: ${model.criticalItems}'),
          Text('Próximo passo: ${model.nextSuggestedStep}'),
          if (model.confidenceLabel != null)
            PlayConfidenceBadge(label: model.confidenceLabel!),
        ],
      ),
    );
  }
}

class PlayCommercialPanel extends StatelessWidget {
  const PlayCommercialPanel({super.key, required this.model});

  final PlayCommercialSummaryViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canCommercialCopilot',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Commercial Copilot',
        child: Text(
          'Nenhum resumo comercial ainda.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Commercial Copilot',
      trailing: PlayStatusBadge(label: model.opportunityLevel ?? '—'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(model.overallSituation ?? ''),
          Text('Cliente: ${model.client}'),
          Text('Evento: ${model.event}'),
          Text(
            'Pendências: ${model.pending} · Riscos: ${model.risks} · '
            'Oportunidades: ${model.opportunities}',
          ),
          Text('Próxima ação: ${model.nextAction}'),
          Text('Próximo contato: ${model.nextContact}'),
          if (model.riskDetails.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Riscos', style: AppTextStyles.titleSmall),
            for (final r in model.riskDetails) PlayCommercialRiskCard(text: r),
          ],
          if (model.opportunityDetails.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Oportunidades', style: AppTextStyles.titleSmall),
            for (final o in model.opportunityDetails)
              PlayCommercialOpportunityCard(text: o),
          ],
        ],
      ),
    );
  }
}

class PlayCommercialRiskCard extends StatelessWidget {
  const PlayCommercialRiskCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: const Icon(Icons.warning_amber_outlined),
      title: Text(text, style: AppTextStyles.bodyMedium),
    );
  }
}

class PlayCommercialOpportunityCard extends StatelessWidget {
  const PlayCommercialOpportunityCard({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      leading: const Icon(Icons.lightbulb_outline),
      title: Text(text, style: AppTextStyles.bodyMedium),
    );
  }
}

class PlayRecommendationCard extends StatelessWidget {
  const PlayRecommendationCard({super.key, required this.model});

  final PlayRecommendationViewModel model;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(model.title),
      subtitle: Text(
        '${model.typeLabel} · ${model.priorityLabel} · ${model.statusLabel}\n'
        '${model.reason} · ${model.confidenceLabel}',
      ),
      isThreeLine: true,
    );
  }
}

class PlayInsightCard extends StatelessWidget {
  const PlayInsightCard({super.key, required this.model});

  final PlayInsightViewModel model;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(model.title),
      subtitle: Text(
        '${model.typeLabel} · ${model.severityLabel}\n'
        '${model.description}\n'
        'Fontes: ${model.sourcesLabel} · ${model.confidenceLabel}',
      ),
      isThreeLine: true,
    );
  }
}

class PlayMultimodalAnalysisCard extends StatelessWidget {
  const PlayMultimodalAnalysisCard({super.key, required this.model});

  final PlayMultimodalSummaryViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canMultimodalIntelligence',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Multimodal (textual)',
        child: Text(
          'O provider local ainda não interpreta mídia real. '
          'Use uma descrição ou transcrição textual.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Multimodal (textual)',
      trailing: PlayStatusBadge(label: model.overallStatus ?? '—'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'O provider local ainda não interpreta mídia real. '
            'Use uma descrição ou transcrição textual.',
            style: AppTextStyles.bodyMedium,
          ),
          Text('Observações: ${model.observationCount}'),
          Text('Requisitos: ${model.requirementCount} (não confirmados)'),
          Text('Riscos: ${model.riskCount}'),
          if (model.mainFindings.isNotEmpty)
            Text('Achados: ${model.mainFindings.join('; ')}'),
          if (model.pendingConfirmations.isNotEmpty)
            Text(
              'Confirmações pendentes: ${model.pendingConfirmations.length}',
            ),
          if (model.limitations.isNotEmpty)
            Text('Limitações: ${model.limitations.first}'),
          if (model.confidenceLabel != null)
            PlayConfidenceBadge(label: model.confidenceLabel!),
        ],
      ),
    );
  }
}

class PlayProposalPanel extends StatelessWidget {
  const PlayProposalPanel({super.key, required this.model});

  final PlayProposalSummaryViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canProposalCopilot',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Proposal Copilot',
        child: Text(
          'Nenhum resumo de proposta ainda. Pergunte sobre pendências, '
          'riscos ou se está pronto para montar a proposta.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Proposal Copilot',
      trailing: PlayStatusBadge(
        label: 'Readiness ${model.readinessScore ?? 0}',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(model.headline ?? ''),
          Text('Estágio: ${model.stageLabel}'),
          Text('Cliente: ${model.client ?? '—'}'),
          Text('Evento: ${model.event ?? '—'}'),
          Text(
            model.readyForProposal
                ? 'Pronto para montar proposta (manual).'
                : 'Ainda não pronto para proposta completa.',
          ),
          if (model.nextFocus != null) Text('Foco: ${model.nextFocus}'),
          const SizedBox(height: 8),
          const Text('Checklist', style: AppTextStyles.titleSmall),
          for (final c in model.checklist) Text('· $c'),
          if (model.pending.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Pendências', style: AppTextStyles.titleSmall),
            for (final p in model.pending) Text('· $p'),
          ],
          if (model.risks.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Riscos', style: AppTextStyles.titleSmall),
            for (final r in model.risks) Text('· $r'),
          ],
          if (model.opportunities.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Oportunidades', style: AppTextStyles.titleSmall),
            for (final o in model.opportunities) Text('· $o'),
          ],
          if (model.suggestions.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Perguntas sugeridas', style: AppTextStyles.titleSmall),
            for (final s in model.suggestions) Text('· $s'),
          ],
        ],
      ),
    );
  }
}

class PlayLifecyclePanel extends StatelessWidget {
  const PlayLifecyclePanel({super.key, required this.model});

  final PlayLifecycleSummaryViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canEventLifecycle',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Lifecycle',
        child: Text(
          'Nenhum ciclo de vida ainda. Pergunte “Como está meu evento?” '
          'ou “Qual o próximo passo?”.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Lifecycle',
      trailing: PlayStatusBadge(label: model.healthLabel ?? '—'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Fase atual: ${model.currentPhase}'),
          Text(model.headline ?? ''),
          const SizedBox(height: 8),
          Text('Progresso geral: ${model.overallProgress}%'),
          LinearProgressIndicator(
            value: ((model.overallProgress ?? 0).clamp(0, 100)) / 100,
          ),
          Text(
            'Planning ${model.planningPercent}% · '
            'Checklist ${model.checklistPercent}% · '
            'Commercial ${model.commercialPercent}% · '
            'Operational ${model.operationalPercent}% · '
            'Proposal ${model.proposalPercent}%',
          ),
          const SizedBox(height: 8),
          const Text('Timeline', style: AppTextStyles.titleSmall),
          for (final t in model.timeline) Text(t),
          const SizedBox(height: 8),
          const Text('Saúde', style: AppTextStyles.titleSmall),
          Text('Health: ${model.healthLabel}'),
          Text('Progress: ${model.overallProgress}%'),
          if (model.blockers.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Bloqueios', style: AppTextStyles.titleSmall),
            for (final b in model.blockers) Text('· $b'),
          ],
          if (model.criticalRisks.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Critical Risks', style: AppTextStyles.titleSmall),
            for (final r in model.criticalRisks) Text('· $r'),
          ],
          if (model.pendingItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Pending Items', style: AppTextStyles.titleSmall),
            for (final p in model.pendingItems) Text('· $p'),
          ],
          if (model.dependencies.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Dependências', style: AppTextStyles.titleSmall),
            for (final d in model.dependencies) Text('· $d'),
          ],
          if (model.milestones.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Marcos', style: AppTextStyles.titleSmall),
            for (final m in model.milestones) Text('· $m'),
          ],
          if (model.nextAction != null) ...[
            const SizedBox(height: 8),
            const Text('Próxima ação', style: AppTextStyles.titleSmall),
            Text(model.nextAction!),
          ],
        ],
      ),
    );
  }
}

class PlayDailyOperationsPanel extends StatelessWidget {
  const PlayDailyOperationsPanel({super.key, required this.model});

  final PlayDailyOperationsViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canDailyOperations',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Hoje',
        child: Text(
          'Nenhum resumo do dia ainda. Pergunte “Como está meu dia?” '
          'ou “O que precisa da minha atenção?”.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Hoje',
      trailing: PlayStatusBadge(label: model.dateLabel ?? '—'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Resumo Executivo', style: AppTextStyles.titleSmall),
          Text(model.executiveSummary ?? ''),
          if (model.priorities.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Prioridades', style: AppTextStyles.titleSmall),
            for (final p in model.priorities) Text('· $p'),
          ],
          if (model.eventsToday.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Eventos', style: AppTextStyles.titleSmall),
            for (final e in model.eventsToday) Text('· $e'),
          ],
          if (model.alerts.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Alertas', style: AppTextStyles.titleSmall),
            for (final a in model.alerts) Text('· $a'),
          ],
          if (model.nextSteps.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Próximas ações', style: AppTextStyles.titleSmall),
            for (final n in model.nextSteps) Text('· $n'),
          ],
        ],
      ),
    );
  }
}

class PlayPreparationPanel extends StatelessWidget {
  const PlayPreparationPanel({super.key, required this.model});

  final PlayPreparationViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canEventPreparation',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Preparação',
        child: Text(
          'Nenhum Ready Check ainda. Pergunte “Meu evento está pronto?” '
          'ou “Posso iniciar a montagem?”.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Preparação',
      trailing: PlayStatusBadge(
        label:
            '${model.readinessPercent ?? 0}% · ${model.readinessLabel ?? '—'}',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Readiness', style: AppTextStyles.titleSmall),
          Text(model.summary ?? ''),
          if (model.checklist.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Checklist', style: AppTextStyles.titleSmall),
            for (final c in model.checklist) Text('· $c'),
          ],
          if (model.categories.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Categorias', style: AppTextStyles.titleSmall),
            for (final c in model.categories) Text('· $c'),
          ],
          if (model.issues.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Problemas', style: AppTextStyles.titleSmall),
            for (final i in model.issues) Text('· $i'),
          ],
          if (model.recommendations.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Recomendações', style: AppTextStyles.titleSmall),
            for (final r in model.recommendations) Text('· $r'),
          ],
        ],
      ),
    );
  }
}

class PlayEventBrainPanel extends StatelessWidget {
  const PlayEventBrainPanel({super.key, required this.model});

  final PlayEventBrainViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canEventBrain',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Executive',
        child: Text(
          'Nenhuma visão executiva ainda. Pergunte “Qual é a situação geral?” '
          'ou “Qual decisão devo tomar agora?”.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Executive',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Resumo Executivo', style: AppTextStyles.titleSmall),
          Text(model.summary ?? ''),
          if (model.priorities.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Prioridades', style: AppTextStyles.titleSmall),
            for (final p in model.priorities) Text('· $p'),
          ],
          if (model.risks.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Riscos', style: AppTextStyles.titleSmall),
            for (final r in model.risks) Text('· $r'),
          ],
          if (model.conflicts.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Conflitos', style: AppTextStyles.titleSmall),
            for (final c in model.conflicts) Text('· $c'),
          ],
          if (model.opportunities.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Oportunidades', style: AppTextStyles.titleSmall),
            for (final o in model.opportunities) Text('· $o'),
          ],
          if (model.recommendations.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Recomendações', style: AppTextStyles.titleSmall),
            for (final r in model.recommendations) Text('· $r'),
          ],
        ],
      ),
    );
  }
}

class PlayOrchestratorDebugPanel extends StatelessWidget {
  const PlayOrchestratorDebugPanel({super.key, required this.model});

  final PlayOrchestratorDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayOrchestratorDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Orchestrator Debug',
        child: Text(
          'Nenhum plano de sessão ainda. Envie uma mensagem no PLAY.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Orchestrator Debug',
      trailing: PlayStatusBadge(label: '${model.totalDurationMs ?? 0}ms'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Plano', style: AppTextStyles.titleSmall),
          Text('${model.planKind}: ${model.planReason ?? ''}'),
          if (model.modules.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Módulos consultados', style: AppTextStyles.titleSmall),
            Text(model.modules.join(' → ')),
          ],
          if (model.results.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Resultados', style: AppTextStyles.titleSmall),
            for (final r in model.results) Text('· $r'),
          ],
          if (model.contextSummaryLines.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Contexto', style: AppTextStyles.titleSmall),
            for (final c in model.contextSummaryLines) Text('· $c'),
          ],
        ],
      ),
    );
  }
}

class PlayContextMemoryDebugPanel extends StatelessWidget {
  const PlayContextMemoryDebugPanel({super.key, required this.model});

  final PlayContextMemoryDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canContextMemoryDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Context Memory Debug',
        child: Text(
          'Nenhum contexto de sessão ainda. Envie uma mensagem no PLAY.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Context Memory Debug',
      trailing: PlayStatusBadge(label: model.resolutionStatus ?? 'ativo'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Contexto ativo', style: AppTextStyles.titleSmall),
          Text(model.mainSubject ?? 'Sem assunto principal'),
          if (model.entities.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Entidades', style: AppTextStyles.titleSmall),
            for (final e in model.entities) Text('· $e'),
          ],
          if (model.recentIntents.isNotEmpty ||
              model.recentModules.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Histórico', style: AppTextStyles.titleSmall),
            if (model.recentIntents.isNotEmpty)
              Text('Intents: ${model.recentIntents.join(', ')}'),
            if (model.recentModules.isNotEmpty)
              Text('Módulos: ${model.recentModules.join(', ')}'),
          ],
          if (model.resolutionReason != null &&
              model.resolutionReason!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Resolução: ${model.resolutionReason}'),
          ],
          if (model.enrichedPhrase != null) ...[
            const SizedBox(height: 4),
            Text('Enriquecido: ${model.enrichedPhrase}'),
          ],
        ],
      ),
    );
  }
}

class PlayExecutiveTimelineDebugPanel extends StatelessWidget {
  const PlayExecutiveTimelineDebugPanel({super.key, required this.model});

  final PlayExecutiveTimelineDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canExecutiveTimelineDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Executive Timeline Debug',
        child: Text(
          'Timeline vazia — nenhum fato conhecido dos módulos.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Executive Timeline Debug',
      trailing: PlayStatusBadge(label: '${model.entryCount} entradas'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Ordenação', style: AppTextStyles.titleSmall),
          Text(model.sortOrderLabel),
          if (model.sources.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Origem', style: AppTextStyles.titleSmall),
            Text(model.sources.join(' · ')),
          ],
          if (model.sectionLabels.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Timeline', style: AppTextStyles.titleSmall),
            Text('Seções: ${model.sectionLabels.join(', ')}'),
          ],
          if (model.entryLines.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text('Entradas', style: AppTextStyles.titleSmall),
            for (final line in model.entryLines) Text('· $line'),
          ],
          const SizedBox(height: 8),
          Text(
            'Tempo: gerado=${model.generated} · ordenado=${model.sorted} · '
            'merged=${model.merged}',
          ),
        ],
      ),
    );
  }
}

class PlayCrossModuleInsightsDebugPanel extends StatelessWidget {
  const PlayCrossModuleInsightsDebugPanel({super.key, required this.model});

  final PlayCrossModuleInsightsDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canCrossModuleInsightsDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty) {
      return const PlaySectionCard(
        title: 'Cross Module Insights Debug',
        child: Text(
          'Nenhuma relação entre módulos detectada.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'Cross Module Insights Debug',
      trailing: PlayStatusBadge(label: '${model.insightCount} insights'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.severities.isNotEmpty) ...[
            const Text('Severidade', style: AppTextStyles.titleSmall),
            Text(model.severities.join(' · ')),
            const SizedBox(height: 8),
          ],
          if (model.relationships.isNotEmpty) ...[
            const Text('Relações', style: AppTextStyles.titleSmall),
            Text(model.relationships.join(' · ')),
            const SizedBox(height: 8),
          ],
          if (model.sources.isNotEmpty) ...[
            const Text('Origens', style: AppTextStyles.titleSmall),
            Text(model.sources.join(' · ')),
            const SizedBox(height: 8),
          ],
          if (model.insightLines.isNotEmpty) ...[
            const Text('Insights', style: AppTextStyles.titleSmall),
            for (final line in model.insightLines) Text('· $line'),
          ],
        ],
      ),
    );
  }
}

class PlayResponseBuilderDebugPanel extends StatelessWidget {
  const PlayResponseBuilderDebugPanel({super.key, required this.model});

  final PlayResponseBuilderDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayResponseBuilderDebug',
        child: SizedBox.shrink(),
      );
    }
    if (model.empty && model.statusLabel == null) {
      return const PlaySectionCard(
        title: 'PLAY Response Builder Debug',
        child: Text(
          'Nenhuma composição de resposta disponível.',
          style: AppTextStyles.bodyMedium,
        ),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Response Builder Debug',
      trailing: PlayStatusBadge(label: '${model.sectionCount} seções'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (model.statusLabel != null) ...[
            const Text('Status', style: AppTextStyles.titleSmall),
            Text(model.statusLabel!),
            const SizedBox(height: 8),
          ],
          if (model.blueprintId != null) ...[
            const Text('Blueprint', style: AppTextStyles.titleSmall),
            Text(
              model.blueprintId!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
          ],
          if (model.sectionLabels.isNotEmpty) ...[
            const Text('Seções', style: AppTextStyles.titleSmall),
            Text(model.sectionLabels.join(' · ')),
            const SizedBox(height: 8),
          ],
          if (model.limitationCodes.isNotEmpty) ...[
            const Text('Limitações', style: AppTextStyles.titleSmall),
            Text(model.limitationCodes.join(' · ')),
            const SizedBox(height: 8),
          ],
          if (model.itemLines.isNotEmpty) ...[
            const Text('Itens', style: AppTextStyles.titleSmall),
            for (final line in model.itemLines.take(8)) Text('· $line'),
          ],
        ],
      ),
    );
  }
}

/// Main PLAY workspace: conversation + side panels.
class PlayWorkspacePanel extends StatefulWidget {
  const PlayWorkspacePanel({
    super.key,
    required this.capabilities,
    this.controller,
    this.quoteSummaryPort,
    this.aiConsentDestination,
    this.photoPicker,
    this.photoStore,
    this.photoIngest,
    this.photoIdGenerator,
    this.speechPort,
  });

  final AssistantCapabilities capabilities;
  final PlayConversationController? controller;
  final PlayQuoteSummaryPort? quoteSummaryPort;
  final PlayAiConsentDestination? aiConsentDestination;
  final PlayLocalPhotoPickerPort? photoPicker;
  final PlayLocalPhotoStorePort? photoStore;
  final PlayLocalPhotoIngestService? photoIngest;
  final PlayLocalPhotoIdGenerator? photoIdGenerator;
  final PlayLocalSpeechPort? speechPort;

  @override
  State<PlayWorkspacePanel> createState() => _PlayWorkspacePanelState();
}

class _PlayWorkspacePanelState extends State<PlayWorkspacePanel>
    with WidgetsBindingObserver {
  late final PlayConversationController _controller;
  late final TextEditingController _composer;
  late final FocusNode _composerFocus;
  final _scroll = ScrollController();
  String? _appliedSpeechEditSessionId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _composer = TextEditingController();
    _composerFocus = FocusNode();
    _controller =
        widget.controller ??
        PlayConversationController(
          capabilities: widget.capabilities,
          quoteSummaryPort: widget.quoteSummaryPort,
          aiConsentDestination: widget.aiConsentDestination,
          photoPicker: widget.photoPicker,
          photoStore: widget.photoStore,
          photoIngest: widget.photoIngest,
          photoIdGenerator: widget.photoIdGenerator,
          speechPort: widget.speechPort,
        );
    _controller.addListener(_onChanged);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_controller.cancelLocalSpeechForLifecycle());
    }
  }

  void _onChanged() {
    if (!mounted) return;
    _tryApplyPendingSpeechEdit();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _tryApplyPendingSpeechEdit() {
    final pending = _controller.pendingSpeechComposerEdit;
    if (pending == null) return;
    if (_appliedSpeechEditSessionId == pending.sessionId) {
      _controller.consumePendingSpeechComposerEdit();
      return;
    }
    final anchor = _controller.speechComposerAnchor;
    final edit = _controller.consumePendingSpeechComposerEdit();
    if (edit == null) return;
    _appliedSpeechEditSessionId = edit.sessionId;
    final current = _composer.text;
    final cursor = _composer.selection.isValid
        ? _composer.selection.extentOffset
        : current.length;
    final offset = anchor == null
        ? edit.insertionOffset.clamp(0, current.length)
        : resolveSpeechInsertionOffset(
            anchor: anchor,
            currentText: current,
            currentCursor: cursor,
          );
    final next = applySpeechInsertion(
      original: current,
      offset: offset,
      insert: edit.insertText,
    );
    _composer.value = TextEditingValue(
      text: next.text,
      selection: TextSelection.collapsed(offset: next.caretOffset),
    );
    _composerFocus.requestFocus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_onChanged);
    if (widget.controller == null) {
      _controller.dispose();
    }
    _composer.dispose();
    _composerFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// FEATURE-017 — fill composer only; never auto-send.
  /// FEATURE-018 — arm continuity when capability is on (lookup in messages).
  void _openAiConsentDialog(String messageId) {
    PlayMessageViewModel? msg;
    for (final m in _controller.messages) {
      if (m.id == messageId) {
        msg = m;
        break;
      }
    }
    final result = msg?.aiConsent;
    if (result == null) return;
    final disclosureId = result.disclosure?.id;
    if (disclosureId != null) {
      _controller.markAiDisclosureViewed(
        messageId: messageId,
        disclosureId: disclosureId,
      );
    }
    final isActive =
        _controller.hasActiveGrantedConsent &&
        _controller.activeGrantedReceipt?.messageId == messageId &&
        _controller.activeGrantedReceipt?.disclosureId == disclosureId;
    final hasPrepared =
        _controller.hasPreparedConsentedRequest &&
        _controller
                .consentedRequestForMessage(messageId)
                ?.hasPreparedEnvelope ==
            true;
    final model = PlayAiConsentViewModel.fromResult(
      result,
      enabled: true,
      isActiveGrantForMessage: isActive,
      isCurrentConsentContext: _controller.isCurrentConsentContext(messageId),
      hasPreparedRequest: hasPrepared,
      prepareEnabled: widget.capabilities.canPlayConsentedRequestEnvelope,
      executeEnabled: widget.capabilities.canPlayAuthorizedLocalModelExecution,
      isBusy: _controller.isSending || _controller.isPreparingConsentedRequest,
      isExecuting: _controller.isExecutingAuthorizedLocal,
    );
    showDialog<void>(
      context: context,
      builder: (ctx) => PlayAiConsentTransparencyDialog(
        model: model,
        onDeny: () => _controller.denyAiConsent(messageId: messageId),
        onAuthorizeOnce: () =>
            _controller.grantAiConsentOnce(messageId: messageId),
        onRevoke: () => _controller.revokeAiConsent(messageId: messageId),
        onPrepareRequest: () {
          _controller.prepareConsentedAiRequest(messageId: messageId);
          Navigator.of(ctx).pop();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _openAiConsentDialog(messageId);
          });
        },
        onExecuteLocalModel: () {
          Navigator.of(ctx).pop();
          _controller.executeAuthorizedLocalModel(messageId: messageId);
        },
      ),
    );
  }

  void _fillComposerFromFollowUp(PlayGuidedFollowUpSelection selection) {
    final text = selection.text;
    _composer.text = text;
    _composer.selection = TextSelection.collapsed(offset: text.length);
    _composerFocus.requestFocus();
    _controller.markGuidedFollowUpSelected(
      messageId: selection.messageId,
      followUpId: selection.followUpId,
    );
    _controller.armFollowUpAnchor(
      sourceMessageId: selection.messageId,
      followUpId: selection.followUpId,
    );
  }

  Future<void> _send() async {
    final text = _composer.text;
    final hasDraftPhoto =
        widget.capabilities.canPlayLocalPhotoAttach &&
        _controller.draftPhotoAttachment != null;
    if (text.trim().isEmpty && !hasDraftPhoto) return;
    if (_controller.isPhotoBusy ||
        _controller.isSpeechBusy ||
        _controller.isSending) {
      return;
    }
    _composer.clear();
    await _controller.send(text);
  }

  Future<void> _startSpeech() async {
    if (!_controller.canStartLocalSpeech) return;
    final sel = _composer.selection;
    final base = sel.isValid ? sel.baseOffset : _composer.text.length;
    final extent = sel.isValid ? sel.extentOffset : _composer.text.length;
    await _controller.startLocalSpeech(
      composerText: _composer.text,
      selectionBase: base,
      selectionExtent: extent,
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1024;
    final medium = width >= 800 && width < 1024;
    final conversation = _buildConversation();
    final panels = _buildPanels();

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 3, child: conversation),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: SingleChildScrollView(child: panels)),
        ],
      );
    }
    if (medium) {
      return DefaultTabController(
        length: 2,
        child: Column(
          children: [
            const TabBar(
              tabs: [
                Tab(text: 'Conversa'),
                Tab(text: 'Painéis'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  conversation,
                  SingleChildScrollView(child: panels),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        Expanded(flex: 3, child: conversation),
        const Divider(height: 1),
        Expanded(flex: 2, child: SingleChildScrollView(child: panels)),
      ],
    );
  }

  Widget _buildConversation() {
    final msgs = _controller.messages;
    final sending = _controller.isSending;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'PLAY — Assistente inteligente do EventPRO',
                style: AppTextStyles.titleSmall,
              ),
            ),
            Tooltip(
              message: 'Limpar conversa',
              child: IconButton(
                onPressed: _controller.clearConversation,
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: msgs.isEmpty && !sending
              ? PlayEmptyState(
                  onSuggestion: (s) {
                    _composer.text = s;
                    _send();
                  },
                )
              : SingleChildScrollView(
                  controller: _scroll,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final m in msgs)
                        PlayMessageBubble(
                          key: ValueKey(m.id),
                          message: m,
                          onEvidencePanelViewed:
                              _controller.markEvidencePanelViewed,
                          onEvidenceItemExpanded:
                              _controller.markEvidenceItemExpanded,
                          resolveEvidenceLink: _controller.resolveEvidenceLink,
                          onLinkCoveragePanelViewed:
                              _controller.markLinkCoveragePanelViewed,
                          onLinkCoverageSourceOpened:
                              _controller.markLinkCoverageSourceOpened,
                          onDecisionBriefViewed:
                              _controller.markDecisionBriefViewed,
                          onDecisionBriefItemExpanded:
                              _controller.markDecisionBriefItemExpanded,
                          onGuidedFollowUpsViewed:
                              _controller.markGuidedFollowUpsViewed,
                          onGuidedFollowUpSelected: _fillComposerFromFollowUp,
                          guidedFollowUpsEnabled: !sending,
                          onTurnIntegrityPanelViewed:
                              _controller.markTurnIntegrityPanelViewed,
                          aiConsentEnabled:
                              widget.capabilities.canPlayAiConsent,
                          onReviewAiConsent: _openAiConsentDialog,
                          authorizedLocalDebugEnabled: widget
                              .capabilities
                              .canPlayAuthorizedLocalModelExecutionDebug,
                          modelOutputIntegrityEnabled: widget
                              .capabilities
                              .canPlayModelOutputIntegrity,
                          modelOutputIntegrityDebugEnabled: widget
                              .capabilities
                              .canPlayModelOutputIntegrityDebug,
                          loadLocalPhotoThumbnail:
                              widget.capabilities.canPlayLocalPhotoAttach
                              ? _controller.readMessageThumbnailBytes
                              : null,
                          onLocalPhotoPreviewFailure:
                              widget.capabilities.canPlayLocalPhotoAttach
                              ? () =>
                                    _controller.discardBrokenMessagePhoto(m.id)
                              : null,
                        ),
                    ],
                  ),
                ),
        ),
        if (sending) const PlayLoadingIndicator(),
        if (_controller.errorMessage != null)
          PlayErrorView(message: _controller.errorMessage!),
        if (widget.capabilities.canPlayLocalPhotoAttach) ...[
          if (_controller.photoAttachError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _controller.photoAttachError!,
                style: AppTextStyles.caption.copyWith(color: Colors.redAccent),
              ),
            ),
          if (_controller.draftPhotoAttachment != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PlayLocalPhotoThumbnail(
                    cacheKey: _controller.draftPhotoAttachment!.attachmentId,
                    loader: _controller.readDraftThumbnailBytes,
                    onLoadFailure: () {
                      _controller.discardBrokenDraftPhoto();
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          PlayLocalPhotoLimits.userDisclaimerPt,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.secondaryText,
                          ),
                        ),
                        TextButton(
                          onPressed: sending ||
                                  _controller.isPhotoBusy ||
                                  _controller.isSpeechBusy
                              ? null
                              : () => _controller.removeDraftPhoto(),
                          child: const Text('Remover foto'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: !_controller.canAttachLocalPhoto ||
                        sending ||
                        _controller.isSpeechBusy
                    ? null
                    : () => _controller.attachLocalPhoto(),
                icon: const Icon(Icons.photo_outlined, size: 18),
                label: Text(
                  _controller.draftPhotoAttachment == null
                      ? 'Anexar foto'
                      : 'Substituir foto',
                ),
              ),
            ),
          ),
        ],
        if (widget.capabilities.canPlayLocalSpeechInput &&
            widget.speechPort != null &&
            widget.speechPort!.isPlatformSupported) ...[
          if (_controller.speechErrorMessage != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _controller.speechErrorMessage!,
                style: AppTextStyles.caption.copyWith(color: Colors.redAccent),
              ),
            ),
          if (_controller.isSpeechBusy &&
              _controller.speechPartialText != null &&
              _controller.speechPartialText!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _controller.speechPartialText!,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.secondaryText,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!_controller.isSpeechBusy)
                  OutlinedButton.icon(
                    key: const Key('play_local_speech_start'),
                    onPressed: sending || !_controller.canStartLocalSpeech
                        ? null
                        : () => unawaited(_startSpeech()),
                    icon: const Icon(Icons.mic_none, size: 18),
                    label: const Text('Falar com o PLAY'),
                  ),
                if (_controller.speechStatus ==
                    PlayLocalSpeechUiStatus.listening) ...[
                  FilledButton.tonalIcon(
                    key: const Key('play_local_speech_finish'),
                    onPressed: () => unawaited(_controller.finishLocalSpeech()),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Finalizar fala'),
                  ),
                  OutlinedButton(
                    key: const Key('play_local_speech_cancel'),
                    onPressed: () => unawaited(_controller.cancelLocalSpeech()),
                    child: const Text('Cancelar fala'),
                  ),
                ],
                if (_controller.speechStatus ==
                    PlayLocalSpeechUiStatus.processingFinalResult)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                if (_controller.speechStatus ==
                    PlayLocalSpeechUiStatus.requestingPermission)
                  Text(
                    'Solicitando permissão…',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (widget.capabilities.canPlayFollowUpContinuity &&
            _controller.continuityBannerAnchor != null &&
            _controller.followUpAnchorPhase != PlayFollowUpAnchorPhase.none)
          PlayFollowUpContinuityBanner(
            anchor: _controller.continuityBannerAnchor!,
            phase: _controller.followUpAnchorPhase,
            cancelEnabled: !sending &&
                !_controller.isPhotoBusy &&
                !_controller.isSpeechBusy,
            onCancel: _controller.cancelFollowUpAnchor,
          ),
        PlayComposer(
          controller: _composer,
          focusNode: _composerFocus,
          onSend: _send,
          enabled: !sending &&
              !_controller.isPhotoBusy &&
              !_controller.isSpeechBusy,
        ),
      ],
    );
  }

  Widget _buildPanels() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_controller.operational != null)
          PlayOperationalOverview(model: _controller.operational!),
        const SizedBox(height: 8),
        if (_controller.commercial != null)
          PlayCommercialPanel(model: _controller.commercial!),
        const SizedBox(height: 8),
        if (_controller.proposal != null)
          PlayProposalPanel(model: _controller.proposal!),
        const SizedBox(height: 8),
        if (_controller.lifecycle != null)
          PlayLifecyclePanel(model: _controller.lifecycle!),
        const SizedBox(height: 8),
        if (_controller.daily != null)
          PlayDailyOperationsPanel(model: _controller.daily!),
        const SizedBox(height: 8),
        if (_controller.preparation != null)
          PlayPreparationPanel(model: _controller.preparation!),
        const SizedBox(height: 8),
        if (_controller.brain != null)
          PlayEventBrainPanel(model: _controller.brain!),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayOrchestratorDebug &&
            _controller.orchestrator != null)
          PlayOrchestratorDebugPanel(model: _controller.orchestrator!),
        const SizedBox(height: 8),
        if (widget.capabilities.canContextMemoryDebug &&
            _controller.contextMemory != null)
          PlayContextMemoryDebugPanel(model: _controller.contextMemory!),
        const SizedBox(height: 8),
        if (widget.capabilities.canExecutiveTimelineDebug &&
            _controller.executiveTimeline != null)
          PlayExecutiveTimelineDebugPanel(
            model: _controller.executiveTimeline!,
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canCrossModuleInsightsDebug &&
            _controller.crossModuleInsights != null)
          PlayCrossModuleInsightsDebugPanel(
            model: _controller.crossModuleInsights!,
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayResponseBuilderDebug &&
            _controller.playResponseBuilder != null)
          PlayResponseBuilderDebugPanel(
            model: _controller.playResponseBuilder!,
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayEvidenceExplorerDebug)
          PlayEvidenceExplorerDebugPanel(
            model: PlayEvidenceExplorerDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.evidenceExplorer,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayEvidenceLinkCoverageDebug)
          PlayEvidenceLinkCoverageDebugPanel(
            model: PlayEvidenceLinkCoverageDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.evidenceLinkCoverage,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayTurnIntegrityDebug)
          PlayTurnIntegrityDebugPanel(
            model: PlayTurnIntegrityDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.turnIntegrity,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayGroundedContextPackDebug)
          PlayGroundedContextPackDebugPanel(
            model: PlayGroundedContextPackDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.groundedContextPack,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayAiConsentDebug)
          PlayAiConsentDebugPanel(
            model: PlayAiConsentDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.aiConsent,
              enabled: true,
              generation: _controller.consentGeneration,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayConsentedRequestEnvelopeDebug)
          PlayConsentedRequestDebugPanel(
            model: PlayConsentedRequestDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.consentedRequest,
              enabled: true,
              activeLease: _controller.activeAuthorizationLease,
              activeEnvelope: _controller.activeConsentedEnvelope,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayAuthorizedLocalModelExecutionDebug)
          PlayAuthorizedLocalExecutionDebugPanel(
            model: PlayAuthorizedLocalExecutionDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.authorizedLocalExecution,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayModelOutputIntegrityDebug)
          PlayModelOutputIntegrityDebugPanel(
            model: PlayModelOutputIntegrityDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.modelOutputIntegrity,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayDecisionBriefDebug)
          PlayDecisionBriefDebugPanel(
            model: PlayDecisionBriefDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.decisionBrief,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayGuidedFollowUpsDebug)
          PlayGuidedFollowUpsDebugPanel(
            model: PlayGuidedFollowUpsDebugViewModel.fromResult(
              _controller.messages.isEmpty
                  ? null
                  : _controller.messages.last.guidedFollowUps,
              enabled: true,
            ),
          ),
        const SizedBox(height: 8),
        if (widget.capabilities.canPlayFollowUpContinuityDebug)
          PlayFollowUpContinuityDebugPanel(
            model: PlayFollowUpContinuityDebugViewModel.fromResult(
              null,
              enabled: true,
              pendingAnchor: _controller.continuityBannerAnchor,
              phase: _controller.followUpAnchorPhase,
            ),
          ),
        const SizedBox(height: 8),
        if (_controller.recommendations.isNotEmpty)
          PlaySectionCard(
            title: 'Recommendations',
            child: Column(
              children: [
                for (final r in _controller.recommendations)
                  PlayRecommendationCard(model: r),
              ],
            ),
          ),
        if (_controller.insights.isNotEmpty)
          PlaySectionCard(
            title: 'Insights',
            child: Column(
              children: [
                for (final i in _controller.insights) PlayInsightCard(model: i),
              ],
            ),
          ),
        const SizedBox(height: 8),
        PlayMultimodalAnalysisCard(
          model:
              _controller.multimodal ??
              PlayMultimodalSummaryViewModel(
                enabled: widget.capabilities.canMultimodalIntelligence,
                empty: true,
              ),
        ),
      ],
    );
  }
}

/// FEATURE-024/025 — plain-text untrusted model output (presentation-gated).
class PlayAuthorizedLocalExecutionOutputPanel extends StatelessWidget {
  const PlayAuthorizedLocalExecutionOutputPanel({
    super.key,
    required this.result,
    this.integrity,
    this.integrityCapEnabled = false,
  });

  final PlayAuthorizedLocalExecutionResult? result;
  final PlayModelOutputIntegrityResult? integrity;
  final bool integrityCapEnabled;

  static const badgeLabelPt = 'MOCK — não é IA real';
  static const successLabelPt = 'Simulação local concluída';
  static const failureLabelPt = 'Não foi possível concluir a simulação local.';
  static const panelTitlePt = 'Simulação local';
  static const blockedNoticePt =
      'Saída bloqueada pela verificação de integridade.';
  static const cautionDisclaimerPt =
      'Saída verificada com ressalva (conteúdo truncado).';

  @override
  Widget build(BuildContext context) {
    if (result == null) return const SizedBox.shrink();
    final presentation = PlayModelOutputPresentationViewModel.fromResults(
      execution024: result,
      integrity025: integrity,
      integrityCapEnabled: integrityCapEnabled,
    );
    final ok =
        result!.status == PlayAuthorizedLocalExecutionStatus.completed;
    return PlaySectionCard(
      title: panelTitlePt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            badgeLabelPt,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            ok ? successLabelPt : failureLabelPt,
            style: AppTextStyles.bodyMedium,
          ),
          if (presentation.displayText != null) ...[
            const SizedBox(height: 8),
            // Plain Text only — never markdown / links / HTML.
            // Never fallback to output.text when blocked.
            Text(presentation.displayText!, style: AppTextStyles.bodyMedium),
          ],
          if (presentation.showBlockedNotice) ...[
            const SizedBox(height: 8),
            const Text(blockedNoticePt, style: AppTextStyles.bodyMedium),
          ],
          if (presentation.displayWithCaution &&
              presentation.showDisclaimer) ...[
            const SizedBox(height: 4),
            const Text(cautionDisclaimerPt, style: AppTextStyles.bodyMedium),
          ],
          if (!ok &&
              result!.status ==
                  PlayAuthorizedLocalExecutionStatus.providerFailure) ...[
            const SizedBox(height: 4),
            const Text(
              'Uma nova autorização será necessária.',
              style: AppTextStyles.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}

/// FEATURE-024 — debug panel (opaque ids only; gated by capability).
class PlayAuthorizedLocalExecutionDebugPanel extends StatelessWidget {
  const PlayAuthorizedLocalExecutionDebugPanel({
    super.key,
    required this.model,
  });

  final PlayAuthorizedLocalExecutionDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayAuthorizedLocalModelExecutionDebug',
        child: SizedBox.shrink(),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Authorized Local Execution Debug',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Status: ${model.statusLabel ?? '-'}'),
          Text('planId: ${model.planId ?? '-'}'),
          Text('recordId: ${model.recordId ?? '-'}'),
          Text('outputId: ${model.outputId.isEmpty ? '-' : model.outputId}'),
          Text(
            'consumedReceiptKey: '
            '${model.consumedReceiptKey.isEmpty ? '-' : model.consumedReceiptKey}',
          ),
          Text('providerInvoked: ${model.providerInvoked}'),
          Text('consentConsumed: ${model.consentConsumed}'),
          Text('timeout: ${model.timeout}'),
          Text('localExecutionsCompleted: ${model.localExecutionsCompleted}'),
          Text(
            'localExecutionConsentsConsumed: '
            '${model.localExecutionConsentsConsumed}',
          ),
          Text('providerInvocations: ${model.providerInvocations}'),
          Text(
            'contentIsUntrustedModelOutput: '
            '${model.contentIsUntrustedModelOutput}',
          ),
          Text('persistsOutput: ${model.persistsOutput}'),
        ],
      ),
    );
  }
}

/// FEATURE-025 — debug panel (opaque keys only; gated by capability).
class PlayModelOutputIntegrityDebugPanel extends StatelessWidget {
  const PlayModelOutputIntegrityDebugPanel({
    super.key,
    required this.model,
  });

  final PlayModelOutputIntegrityDebugViewModel model;

  @override
  Widget build(BuildContext context) {
    if (!model.enabled) {
      return const AssistantCapabilityGuard(
        enabled: false,
        capabilityName: 'canPlayModelOutputIntegrityDebug',
        child: SizedBox.shrink(),
      );
    }
    return PlaySectionCard(
      title: 'PLAY Model Output Integrity Debug',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Status: ${model.statusLabel ?? '-'}'),
          Text('reviewId: ${model.reviewId.isEmpty ? '-' : model.reviewId}'),
          Text('errorCount: ${model.errorCount}'),
          Text('warningCount: ${model.warningCount}'),
          Text('hasCorrelation: ${model.hasCorrelation}'),
          Text(
            'correlationKey: '
            '${model.correlationKey.isEmpty ? '-' : model.correlationKey}',
          ),
        ],
      ),
    );
  }
}
