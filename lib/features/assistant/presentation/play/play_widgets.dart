import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_card.dart';
import '../../domain/play_evidence_explorer/play_evidence_explorer.dart';
import '../../domain/play_agenda_tools/play_agenda_tools.dart';
import '../../domain/play_agenda_actions/play_agenda_actions.dart';
import '../../domain/play_evidence_link_coverage/play_evidence_link_coverage.dart';
import '../../domain/play_decision_brief/play_decision_brief.dart';
import '../../domain/play_guided_follow_ups/play_guided_follow_ups.dart';
import '../../domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import '../../domain/play_turn_integrity/play_turn_integrity.dart';
import '../../domain/play_authorized_local_model_execution/play_authorized_local_model_execution.dart';
import '../../domain/play_model_output_integrity/play_model_output_integrity.dart';
import '../../domain/play_ai_disclosure_consent/play_ai_disclosure_consent.dart';
import '../../domain/play_local_photo/play_local_photo.dart';
import '../../domain/play_generated_image/play_generated_image_inbox.dart';
import '../../domain/play_generated_image/play_generated_image_saver.dart';
import '../../domain/play_local_speech/play_local_speech.dart';
import '../../domain/play_voice_output/play_voice_output.dart';
import '../../domain/play_quote_summary/play_quote_summary.dart';
import '../../domain/play_revenue_forecast/play_revenue_forecast.dart';
import '../../domain/play_module_query/play_module_query.dart';
import '../../services/play_local_photo_ingest_service.dart';
import '../../services/agent_core/agent_core_gateway.dart';
import '../../services/play_model_orchestrator.dart';
import 'play_evidence_route_resolver.dart';
import '../../services/assistant_capabilities.dart';
import '../assistant_shell/widgets/assistant_shell_shared.dart';
import 'play_conversation_controller.dart';
import 'play_conversation_types.dart';
import 'play_generated_image_card.dart';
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
    this.generatedImageSaver,
    this.showDiagnosticSurfaces = true,
    this.leadingAvatar,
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

  /// IMG-1 — gravação da imagem gerada, oferecida dentro da mensagem.
  ///
  /// `null` não é um erro: significa que esta superfície não oferece salvar, e
  /// o botão simplesmente não aparece — em vez de aparecer e falhar no toque.
  final PlayGeneratedImageSaver? generatedImageSaver;

  /// C5.5 — diagnostic surfaces gate. When false the normal conversation
  /// hides confidence/evidence/brief/traceability/consent/debug cards and
  /// guided follow-up chips, keeping a single clean chat experience. All
  /// components remain available for tests when explicitly enabled.
  final bool showDiagnosticSurfaces;

  /// C5.6 — small, discreet avatar shown next to the DJ PRO AI replies only.
  /// Null for user/system messages; the approved asset is rendered by the
  /// caller via [_DjProMiniAvatar] (same identity, no new animation).
  final Widget? leadingAvatar;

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
    final bubble = Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      constraints: const BoxConstraints(maxWidth: 720),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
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
                if (message.text.trim().isNotEmpty) const SizedBox(height: 8),
              ],
              // IMG-1 — a imagem gerada aparece acima do texto, na mesma
              // mensagem que a anuncia. Sem isto não há "visualização real no
              // chat": o usuário leria "gerei a imagem" sem ver imagem alguma.
              if (message.hasGeneratedImages) ...[
                for (final generated in message.generatedImages)
                  PlayGeneratedImageCard(
                    key: ValueKey('generated-image-${generated.id}'),
                    image: generated,
                    saver: generatedImageSaver,
                  ),
              ],
              // C5.6 — bigger, comfortable reading (16px / 1.5) instead of
              // the administrative 14px panel text.
              if (message.text.trim().isNotEmpty)
                Text(message.text, style: AppTextStyles.bodyLarge),
              if (message.hasFollowUpContinuationMarker) ...[
                const SizedBox(height: 6),
                const PlayFollowUpContinuationMarker(),
              ],
              if (showDiagnosticSurfaces &&
                  message.confidenceLabel != null) ...[
                const SizedBox(height: 6),
                PlayConfidenceBadge(label: message.confidenceLabel!),
              ],
              if (showDiagnosticSurfaces && message.limitation != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Limitação: ${message.limitation}',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
              if (showDiagnosticSurfaces && message.hasEvidencePanel) ...[
                const SizedBox(height: 8),
                PlayEvidenceExplorerPanel(
                  result: message.evidenceExplorer!,
                  onPanelViewed: onEvidencePanelViewed,
                  onItemExpanded: onEvidenceItemExpanded,
                  resolveLink: resolveEvidenceLink,
                ),
              ],
              if (showDiagnosticSurfaces &&
                  message.hasEvidenceLinkCoveragePanel) ...[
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
              if (showDiagnosticSurfaces && message.hasDecisionBriefPanel) ...[
                const SizedBox(height: 8),
                PlayDecisionBriefPanel(
                  result: message.decisionBrief!,
                  onPanelViewed: onDecisionBriefViewed,
                  onItemExpanded: onDecisionBriefItemExpanded,
                ),
              ],
              if (showDiagnosticSurfaces &&
                  message.hasGuidedFollowUpsChips) ...[
                const SizedBox(height: 8),
                PlayGuidedFollowUpsChips(
                  messageId: message.id,
                  result: message.guidedFollowUps!,
                  enabled: guidedFollowUpsEnabled,
                  onViewed: onGuidedFollowUpsViewed,
                  onSelected: onGuidedFollowUpSelected,
                ),
              ],
              if (showDiagnosticSurfaces &&
                  message.hasTurnIntegrityIndicator) ...[
                const SizedBox(height: 8),
                PlayTurnIntegrityIndicator(
                  messageId: message.id,
                  result: message.turnIntegrity!,
                  onPanelViewed: onTurnIntegrityPanelViewed,
                ),
              ],
              if (showDiagnosticSurfaces &&
                  aiConsentEnabled &&
                  message.aiConsent != null) ...[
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
              if (showDiagnosticSurfaces &&
                  message.authorizedLocalExecution != null) ...[
                const SizedBox(height: 8),
                PlayAuthorizedLocalExecutionOutputPanel(
                  result: message.authorizedLocalExecution,
                  integrity: message.modelOutputIntegrity,
                  integrityCapEnabled: modelOutputIntegrityEnabled,
                ),
              ],
              if (showDiagnosticSurfaces && authorizedLocalDebugEnabled) ...[
                const SizedBox(height: 8),
                PlayAuthorizedLocalExecutionDebugPanel(
                  model: PlayAuthorizedLocalExecutionDebugViewModel.fromResult(
                    message.authorizedLocalExecution,
                    enabled: true,
                  ),
                ),
              ],
              if (showDiagnosticSurfaces &&
                  modelOutputIntegrityDebugEnabled) ...[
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
    );
    final leading = leadingAvatar;
    // C5.6 — the small avatar sits beside DJ PRO AI replies (never beside
    // the user), aligned to the bottom of the bubble.
    final withLeading =
        leading != null &&
        message.role == PlayMessageRole.play &&
        !message.isUser;
    return Align(
      alignment: align,
      child: withLeading
          ? Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 8),
                  child: leading,
                ),
                Flexible(child: bubble),
              ],
            )
          : bubble,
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
      title: const Text('Como o DJ PRO AI usará IA'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Semantics(
            label: 'Como o DJ PRO AI usará IA',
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
    this.speechStatus,
    this.speechErrorMessage,
    this.onSendWhileListening,
    this.onMicTap,
    this.micEnabled = true,
    this.onAttachPhoto,
    this.attachPhotoLabel = 'Anexar foto',
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final VoidCallback onSend;
  final bool enabled;

  /// Estado real da captura de voz (IDLE/OUVINDO/PROCESSANDO) — o
  /// visualizador de áudio reage a ele.
  final PlayLocalSpeechUiStatus? speechStatus;

  /// C5.7 — mensagem curta e amigável integrada ao composer (gravação vazia,
  /// permissão negada etc.). Nunca diagnóstico técnico.
  final String? speechErrorMessage;

  /// C5.7 — a seta de envio durante a captura encerra, transcreve e envia.
  final VoidCallback? onSendWhileListening;

  /// Quando fornecido, exibe o botão de microfone integrado ao campo.
  final VoidCallback? onMicTap;
  final bool micEnabled;

  /// Quando fornecido, exibe o botão de anexar mídia integrado ao campo.
  final VoidCallback? onAttachPhoto;
  final String attachPhotoLabel;

  @override
  Widget build(BuildContext context) {
    final status = speechStatus;
    final capturing =
        status == PlayLocalSpeechUiStatus.requestingPermission ||
        status == PlayLocalSpeechUiStatus.listening ||
        status == PlayLocalSpeechUiStatus.processingFinalResult;
    final message = speechErrorMessage;
    final showMessage = message != null && message.trim().isNotEmpty;
    final sendHandler = capturing
        ? onSendWhileListening
        : (enabled ? onSend : null);
    final micTappable = capturing
        ? (onMicTap != null)
        : (enabled && micEnabled && onMicTap != null);
    return CallbackShortcuts(
      bindings: {
        // C5.5 — Enter sends exactly once (the Shortcuts layer consumes the
        // key event, so onSubmitted is removed and no double-send happens).
        // Shift+Enter inserts a newline.
        const SingleActivator(LogicalKeyboardKey.enter): onSend,
        const SingleActivator(LogicalKeyboardKey.enter, shift: true):
            _insertNewline,
      },
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final typing = controller.text.trim().isNotEmpty;
          // Sem animação de brilho: a moldura é sutil em repouso e ganha um
          // fio de ouro mais firme quando há texto (ou verde na captura). Na
          // referência a pílula já nasce com o aro dourado visível.
          final borderColor = capturing
              ? AppColors.success.withValues(alpha: 0.55)
              : typing
              ? AppColors.primary.withValues(alpha: 0.55)
              : AppColors.primary.withValues(alpha: 0.22);
          return Container(
            // Geometria da referência (prancha `DJ PRO AI_ Assistente Dourado
            // Futurista-2`): pílula BAIXA de uma linha — os discos definem a
            // altura (38) e a folga é de 6 em cima e embaixo, o que fecha 50px.
            // A versão anterior somava 44 + 18 = 62 e o campo ficava alto e
            // pesado, sem a leveza da prancha.
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            decoration: BoxDecoration(
              // Integrado ao fundo: o preenchimento é o MESMO preto da tela,
              // quase opaco. Quem desenha a peça é o fio de ouro, não um bloco
              // grafite mais claro flutuando sobre a página.
              color: AppColors.background.withValues(alpha: 0.94),
              // Pílula desenhada no raio da própria altura: a barra da
              // referência tem as pontas totalmente arredondadas.
              borderRadius: BorderRadius.circular(25),
              border: Border.all(color: borderColor),
              // Sombra curta só para separar o campo da barra inferior
              // (mesma cor de superfície). Nada de brilho.
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // C5.7 — feedback elegante integrado ao composer.
                // Nenhum painel, modal ou área auxiliar é aberto.
                if (showMessage)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 4, 10, 2),
                    child: Text(
                      message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                Row(
                  // Campo, microfone e envio compartilham o MESMO eixo
                  // vertical. Com `end` o microfone e o círculo desciam 2–5 px
                  // em relação à linha de texto do campo.
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    if (onAttachPhoto != null)
                      _ComposerAction(
                        tooltip: attachPhotoLabel,
                        // A referência abre a barra com um CLIPE — é o mesmo
                        // anexo de foto que já existia, com o ícone da prancha.
                        icon: Icons.attach_file_rounded,
                        onTap: enabled && !capturing ? onAttachPhoto : null,
                      ),
                    // C5.7 — durante a captura o campo é substituído pelo
                    // waveform/VU discreto: uma única peça, sem textos ou
                    // controles de gravação.
                    Expanded(
                      child: capturing
                          ? const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: _PlayComposerWaveform(),
                            )
                          : TextField(
                              controller: controller,
                              focusNode: focusNode,
                              enabled: enabled,
                              minLines: 1,
                              maxLines: 5,
                              textInputAction: TextInputAction.newline,
                              keyboardType: TextInputType.multiline,
                              // Campo confortável e legível, sem cara de
                              // formulário: sem moldura própria, sem rótulo.
                              // 14,5 é o corpo da prancha para a pílula baixa.
                              style: AppTextStyles.bodyLarge.copyWith(
                                fontFamily: 'Inter',
                                fontSize: 14.5,
                                height: 1.3,
                                color: AppColors.white,
                              ),
                              cursorColor: AppColors.primary,
                              decoration: InputDecoration(
                                hintText: 'Pergunte ao DJ PRO AI...',
                                hintStyle: AppTextStyles.bodyLarge.copyWith(
                                  fontFamily: 'Inter',
                                  fontSize: 14.5,
                                  color: AppColors.secondaryText.withValues(
                                    alpha: 0.62,
                                  ),
                                ),
                                // O tema global pinta os campos com
                                // `filled: true` (grafite mais claro). Aqui o
                                // campo é só texto dentro da pílula: sem fundo
                                // próprio, sem bloco cinza atrás do placeholder.
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                disabledBorder: InputBorder.none,
                                isDense: true,
                                // Centraliza a linha de texto no eixo dos
                                // discos de 38: (38 - 19) / 2 ≈ 9.
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 9,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 2),
                    // Referência do DJ PRO AI: clipe → campo de pergunta →
                    // MICROFONE → enviar. O microfone (disco dourado) encosta
                    // no fim do campo e o envio (disco grafite) fecha a peça,
                    // os três no mesmo eixo vertical.
                    if (onMicTap != null) ...[
                      _ComposerMic(
                        key: const Key('play_local_speech_start'),
                        tooltip: capturing
                            ? 'Encerrar gravação'
                            : (enabled && micEnabled
                                  ? 'Falar com o DJ PRO AI'
                                  : 'Fala indisponível'),
                        capturing: capturing,
                        onTap: micTappable ? onMicTap : null,
                      ),
                      const SizedBox(width: 6),
                    ],
                    _ComposerSend(
                      onTap: sendHandler,
                      capturing: capturing,
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// C5.5 — Shift+Enter inserts a newline at the current selection.
  void _insertNewline() {
    final value = controller.value;
    final text = value.text;
    final start = value.selection.isValid ? value.selection.start : text.length;
    final end = value.selection.isValid ? value.selection.end : text.length;
    controller.value = TextEditingValue(
      text: text.replaceRange(start, end, '\n'),
      selection: TextSelection.collapsed(offset: start + 1),
    );
  }
}

/// Ação secundária do composer (anexar): alvo de toque confortável, glifo
/// discreto e nada de moldura própria.
class _ComposerAction extends StatelessWidget {
  const _ComposerAction({
    required this.tooltip,
    required this.icon,
    this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 36,
        height: 38,
        child: IconButton(
          onPressed: onTap,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          iconSize: 18,
          icon: Icon(
            icon,
            color: onTap == null
                ? AppColors.secondaryText.withValues(alpha: 0.42)
                : AppColors.secondaryText,
          ),
        ),
      ),
    );
  }
}

/// MICROFONE do composer do DJ PRO AI — o botão de fala da referência.
///
/// Na referência oficial (`DJ PRO AI_ Assistente Dourado Futurista-2`) o
/// microfone é o DISCO DOURADO cheio do campo, com o glifo escuro por cima, e
/// fica imediatamente à esquerda do envio. Durante a captura ele acende em
/// verde. O toque continua sendo o mesmo que já funcionava — nada de
/// reconhecimento, permissão ou fluxo é alterado aqui.
class _ComposerMic extends StatelessWidget {
  const _ComposerMic({
    super.key,
    required this.tooltip,
    required this.capturing,
    required this.onTap,
  });

  /// Mesmo diâmetro do botão de envio ([_ComposerSend]) — 38 é o disco da
  /// pílula baixa da prancha; o alvo de toque continua nos 44 do InkResponse.
  static const double _size = 38;

  final String tooltip;
  final bool capturing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = onTap != null;
    final accent = capturing ? AppColors.success : AppColors.primary;
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: _size / 2 + 2,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            // Disco ESCURO com aro dourado — o microfone da prancha aprovada.
            // Desabilitado apenas apaga o aro e o glifo.
            color: AppColors.background.withValues(alpha: 0.55),
            border: Border.all(
              color: active
                  ? accent.withValues(alpha: 0.62)
                  : AppColors.white.withValues(alpha: 0.10),
            ),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.14),
                      blurRadius: 10,
                      spreadRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            capturing ? Icons.mic : Icons.mic_none_rounded,
            size: 18,
            // Glifo DOURADO sobre o disco escuro — é assim na prancha: o aro e
            // o ícone do microfone puxam o ouro, o disco cheio fica no envio.
            color: active
                ? accent
                : AppColors.secondaryText.withValues(alpha: 0.42),
          ),
        ),
      ),
    );
  }
}

/// Envio: disco DOURADO com a seta escura, como na referência.
///
/// Na referência o ouro fechado da barra pertence ao envio — é ele o único
/// disco cheio da composição; o microfone é escuro com aro dourado. Sem texto
/// (ou durante a captura) o disco fica apagado, sem chamar atenção.
class _ComposerSend extends StatelessWidget {
  const _ComposerSend({required this.onTap, required this.capturing});

  /// Mesmo diâmetro do microfone ([_ComposerMic]).
  static const double _size = 38;

  final VoidCallback? onTap;
  final bool capturing;

  @override
  Widget build(BuildContext context) {
    final active = onTap != null;
    return Tooltip(
      message: capturing
          ? 'Concluir e enviar'
          : (active ? 'Enviar' : 'Envio desabilitado'),
      child: MouseRegion(
        cursor: active ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: InkResponse(
          onTap: onTap,
          radius: _size / 2 + 2,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // O disco cheio de ouro da prancha. Apagado quando não há o que
              // enviar — o dourado é o acento de ação, não decoração.
              color: active
                  ? AppColors.primary.withValues(alpha: capturing ? 1.0 : 0.96)
                  : AppColors.white.withValues(alpha: 0.06),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: AppColors.primary.withValues(alpha: 0.26),
                        blurRadius: 12,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              capturing ? Icons.check_rounded : Icons.arrow_upward_rounded,
              size: 17,
              // Glifo escuro sobre o ouro, como na referência.
              color: active
                  ? AppColors.background
                  : AppColors.secondaryText.withValues(alpha: 0.45),
            ),
          ),
        ),
      ),
    );
  }
}

/// C5.7 — waveform discreto integrado ao composer durante a captura.
///
/// Apenas feedback visual de áudio: sem textos, sem botões de gravação, sem
/// painel. A borda dourada/verde do composer permanece como única moldura.
class _PlayComposerWaveform extends StatefulWidget {
  const _PlayComposerWaveform();

  @override
  State<_PlayComposerWaveform> createState() => _PlayComposerWaveformState();
}

class _PlayComposerWaveformState extends State<_PlayComposerWaveform>
    with SingleTickerProviderStateMixin {
  static const int _barCount = 28;
  late final AnimationController _wave;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _wave = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced == _reducedMotion && _wave.isAnimating == !reduced) {
      return;
    }
    _reducedMotion = reduced;
    if (reduced) {
      _wave.stop();
      _wave.value = 0.5;
    } else if (!_wave.isAnimating) {
      _wave.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _wave,
      builder: (context, child) {
        final t = _reducedMotion ? 0.5 : _wave.value;
        return SizedBox(
          height: 26,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              for (var i = 0; i < _barCount; i++)
                Container(
                  width: 2.4,
                  height: 4 + 16 * _bar(i, t),
                  margin: const EdgeInsets.symmetric(horizontal: 1.6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(
                      alpha: 0.55 + 0.45 * _bar(i, t),
                    ),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  double _bar(int i, double t) {
    final wave = math.sin(2 * math.pi * t + i * 0.55);
    final pulse = 0.5 + 0.5 * math.sin(2 * math.pi * t * 1.7 + i * 0.4);
    return 0.3 + 0.7 * (0.5 + 0.5 * wave) * (0.55 + 0.45 * pulse);
  }
}

class PlayEmptyState extends StatefulWidget {
  const PlayEmptyState({
    super.key,
    this.speechStatus,
    this.userName,
    this.onSuggestion,
    this.now,
  });

  /// Estado real da captura de voz — o avatar e as ondas reagem a ele.
  final PlayLocalSpeechUiStatus? speechStatus;

  /// Nome já cadastrado da empresa/representante. Null mantém a saudação sem
  /// nome — nunca um nome inventado.
  final String? userName;

  /// Relógio da saudação. Null segue o aparelho; um instante fixo torna as
  /// capturas de evidência determinísticas (a faixa horária muda a copy).
  final DateTime? now;

  /// Envia uma sugestão de conversa pelo MESMO caminho do composer.
  final ValueChanged<String>? onSuggestion;

  _DjProAvatarInteraction get _interaction {
    final s = speechStatus;
    if (s == PlayLocalSpeechUiStatus.listening) {
      return _DjProAvatarInteraction.listening;
    }
    if (s == PlayLocalSpeechUiStatus.requestingPermission ||
        s == PlayLocalSpeechUiStatus.processingFinalResult) {
      return _DjProAvatarInteraction.processing;
    }
    return _DjProAvatarInteraction.idle;
  }

  @override
  State<PlayEmptyState> createState() => _PlayEmptyStateState();
}

class _PlayEmptyStateState extends State<PlayEmptyState>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath;

  /// `pumpAndSettle` (usado nos testes de widget) só encerra quando NENHUM
  /// frame está agendado. Um laço infinito de animação nunca deixa a árvore
  /// assentar, então o loop contínuo fica desligado apenas sob `flutter test`
  /// — no aparelho ele roda sem parar enquanto a tela do DJ PRO AI está aberta.
  static final bool _isWidgetTest = Platform.environment['FLUTTER_TEST'] == 'true';

  @override
  void initState() {
    super.initState();
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    );
    // Presença viva: respiração contínua (respirar + halo) em laço enquanto a
    // abertura está na tela. Antes ela rodava um ciclo único e congelava.
    if (_isWidgetTest) {
      _breath.forward();
    } else {
      _breath.repeat();
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  /// Reação ao toque/hover no avatar: no aparelho o laço já está rodando, então
  /// só os testes (animação finita) precisam reiniciar o ciclo.
  void _reBreath() {
    if (!_isWidgetTest) return;
    if (!_breath.isAnimating) {
      _breath.forward(from: 0);
    }
  }

  /// Primeiro nome para a saudação de abertura.
  ///
  /// A referência abre com "Boa tarde, Marcelo." — nome curto, em uma linha. A
  /// razão social inteira ("MARCELO PP FESTAS & EVENTOS") quebrava em duas
  /// linhas e empurrava o campo de perguntas para fora do centro da tela.
  String? _shortName(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return null;
    final first = value.split(RegExp(r'\s+')).first;
    if (first.toLowerCase().startsWith('personalize')) return null;
    final lower = first.toLowerCase();
    return '${lower[0].toUpperCase()}${lower.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final width = MediaQuery.sizeOf(context).width;

    // ── GEOMETRIA DA REFERÊNCIA ────────────────────────────────────────────
    // Medidas na referência oficial (`DJ PRO AI_ Assistente Dourado
    // Futurista-2`, tela de 576×1024) e convertidas por LARGURA, que é o eixo
    // que sustenta a composição:
    //   • robô ........ ~75% da largura, centrado, flutuando no preto;
    //   • saudação .... nome em dourado, uma linha;
    //   • subtítulo ... uma linha, sem cartões nem textos extras;
    //   • sem cartões de atalho — eles não existem na referência.
    //
    // As três faixas verticais (topo / robô / texto) são distribuídas na altura
    // disponível nas MESMAS proporções da prancha: o robô ocupa o miolo alto e
    // o bloco de texto fecha logo abaixo dele, com um respiro grande até o
    // compositor — é esse vazio que dá a sensação de flutuar.
    final robotSize = (width * 0.75).clamp(150.0, 340.0).toDouble();

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxHeight;
        // O robô cede quando a tela é curta, antes de qualquer texto ser
        // cortado — mas nunca perde a proporção da referência.
        final maxRobotByHeight = available * 0.47;
        final avatarSize = robotSize < maxRobotByHeight
            ? robotSize
            : maxRobotByHeight;

        // Altura do bloco de texto (saudação + respiro + subtítulo), estimada
        // com os mesmos estilos: serve só para dividir o espaço que sobra.
        final greetingSize = (width * 0.060).clamp(19.0, 27.0);
        final promptSize = (width * 0.0400).clamp(13.5, 18.0);
        final textBlock = greetingSize * 1.24 + 14 + promptSize * 1.3;

        // Faixas verticais da prancha: o robô começa colado no cabeçalho (o
        // brilho dele é que dá o respiro), o texto fecha logo abaixo e o vazio
        // grande fica ENTRE o texto e o compositor — é o que faz o assistente
        // flutuar em vez de virar um formulário empilhado.
        final robotWidget = avatarSize * 1.34;
        final leftover = (available - robotWidget - textBlock).clamp(0.0, 4000.0);
        final topGap = (available * 0.0175).clamp(6.0, 20.0);
        final rest = (leftover - topGap).clamp(0.0, 4000.0);
        final midGap = rest * 0.18;
        final bottomGap = rest * 0.82;

        return SingleChildScrollView(
          padding: EdgeInsets.zero,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: available),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Respiro do topo: na referência o robô começa logo abaixo do
                  // cabeçalho, sem marca intermediária. O lockup vive no
                  // cabeçalho — repeti-lo aqui seria duplicar a marca.
                  SizedBox(height: topGap),
                  MouseRegion(
                    onEnter: (_) => _reBreath(),
                    child: _DjProHeroAvatar(
                      size: avatarSize,
                      reducedMotion: reducedMotion,
                      breath: _breath,
                      interaction: widget._interaction,
                    ),
                  ),
                  // Faixa da saudação: 20 partes de respiro contra 8 do topo e
                  // 12 do rodapé — as proporções medidas na prancha.
                  SizedBox(height: midGap),
                  // SAUDAÇÃO — "Boa tarde, Marcelo." com o nome em DOURADO,
                  // como na referência. O nome nunca é inventado: sem nome
                  // cadastrado a saudação fica só com o cumprimento.
                  _DjProGreeting(
                    text: PlayConversationController.welcomeGreetingAt(
                      widget.now ?? DateTime.now(),
                      name: _shortName(widget.userName),
                    ),
                    highlight: _shortName(widget.userName),
                    fontSize: greetingSize,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    PlayConversationController.welcomePrompt,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: promptSize,
                      fontWeight: FontWeight.w400,
                      height: 1.3,
                      letterSpacing: 0.1,
                      color: AppColors.white.withValues(alpha: 0.78),
                    ),
                  ),
                  SizedBox(height: bottomGap),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Saudação de abertura: cumprimento em branco e o NOME em dourado, em uma
/// única linha — exatamente a hierarquia da referência.
class _DjProGreeting extends StatelessWidget {
  const _DjProGreeting({
    required this.text,
    required this.highlight,
    required this.fontSize,
  });

  /// Texto completo (ex.: "Boa tarde, Marcelo.").
  final String text;

  /// Trecho que recebe o dourado (o primeiro nome). Nulo deixa tudo branco.
  final String? highlight;

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontFamily: 'Inter',
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      height: 1.24,
      letterSpacing: -0.4,
      color: AppColors.white,
    );
    final gold = base.copyWith(color: AppColors.primary);
    final name = highlight;

    if (name == null || name.isEmpty) {
      return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center, style: base);
    }

    // O nome é pintado com o MESMO estilo, só trocando a cor: nenhuma mudança
    // de peso, tamanho ou espaçamento entre os dois trechos. A pontuação que
    // fecha o nome ("Marcelo.") acompanha o dourado, como na referência.
    var index = text.indexOf(name);
    if (index < 0) {
      return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center, style: base);
    }
    var end = index + name.length;
    while (end < text.length && '.!?,'.contains(text[end])) {
      end++;
    }
    final goldPart = text.substring(index, end);

    return Text.rich(
      TextSpan(
        style: base,
        children: [
          if (index > 0) TextSpan(text: text.substring(0, index)),
          TextSpan(text: goldPart, style: gold),
          if (end < text.length) TextSpan(text: text.substring(end)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
    );
  }
}

/// Estado real de interação do avatar — derivado do controller de conversa
/// (fala + envio + resposta). Mantém o avatar como presença viva durante
/// toda a experiência: IDLE → OUVINDO → PROCESSANDO → RESPONDENDO → IDLE.
enum _DjProAvatarInteraction { idle, listening, processing, responding }

/// Avatar 3D do DJ PRO AI com glow dourado respirando, halo de iluminação,
/// ondas discretas e partículas sutis ao redor — a imagem em si nunca é
/// deformada. O avatar é o protagonista: presença, profundidade e vida.
class _DjProHeroAvatar extends StatelessWidget {
  const _DjProHeroAvatar({
    required this.size,
    required this.reducedMotion,
    required this.breath,
    required this.interaction,
  });

  final double size;
  final bool reducedMotion;
  final AnimationController breath;
  final _DjProAvatarInteraction interaction;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: breath,
      builder: (context, child) {
        final t = reducedMotion ? 0.5 : breath.value;
        final listening = interaction == _DjProAvatarInteraction.listening;
        // RESPONDENDO pulsa em fase com a respiração, que agora é um laço
        // contínuo: com o decaimento antigo (`1 - t`) o avatar "renascia" a
        // cada volta do ciclo. O cosseno mantém o pulso suave e sem emenda.
        final activity = switch (interaction) {
          _DjProAvatarInteraction.listening => 1.0,
          _DjProAvatarInteraction.processing => 0.85,
          _DjProAvatarInteraction.responding =>
            0.55 * (0.5 + 0.5 * math.cos(2 * math.pi * t)),
          _DjProAvatarInteraction.idle => 0.0,
        };
        final breathing = 1.0 + 0.03 * math.sin(2 * math.pi * t);
        final glow =
            0.55 +
            0.45 * (0.5 + 0.5 * math.sin(2 * math.pi * t)) +
            activity * 0.25;
        return SizedBox(
          width: size * 1.60,
          height: size * 1.34,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Halo de iluminação atrás do avatar (profundidade).
              Container(
                width: size * 1.28,
                height: size * 1.28,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      AppColors.primary.withValues(alpha: 0.22 * glow + 0.06),
                      AppColors.primary.withValues(alpha: 0.0),
                    ],
                    stops: const [0.25, 1.0],
                  ),
                ),
              ),
              CustomPaint(
                size: Size(size * 1.60, size * 1.34),
                painter: _DjProAmbientPainter(
                  t: t,
                  reducedMotion: reducedMotion,
                  size: size,
                  activity: activity,
                  listening: listening,
                ),
              ),
              Container(
                width: size * 1.18,
                height: size * 1.18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.30 * glow),
                      blurRadius: size * 0.34,
                      spreadRadius: size * 0.05,
                    ),
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.14 * glow),
                      blurRadius: size * 0.20,
                      spreadRadius: 0,
                    ),
                    if (listening)
                      BoxShadow(
                        color: AppColors.success.withValues(alpha: 0.24),
                        blurRadius: size * 0.36,
                        spreadRadius: size * 0.06,
                      ),
                  ],
                ),
              ),
              Transform.translate(
                offset: Offset(0, -size * 0.015 * (1 + 0.5 * activity)),
                child: Transform.scale(
                  scale: breathing,
                  child: Image.asset(
                    'assets/agenda/dj_pro_ai.png',
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Ondas de áudio quase imperceptíveis + partículas sutis ao redor do avatar.
/// Reage ao estado real de fala: `activity` aumenta ondas e partículas.
class _DjProAmbientPainter extends CustomPainter {
  const _DjProAmbientPainter({
    required this.t,
    required this.reducedMotion,
    required this.size,
    this.activity = 0.0,
    this.listening = false,
  });

  final double t;
  final bool reducedMotion;
  final double size;
  final double activity;
  final bool listening;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final gold = AppColors.primary;
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 + activity * 0.8
      ..strokeCap = StrokeCap.round
      ..color = gold.withValues(alpha: 0.26 + activity * 0.30);

    // Órbita: um círculo fino e completo, como o da prancha. É o que faz a
    // cabeça parecer suspensa em um campo de energia em vez de recortada no
    // vazio. Muito discreto em repouso, firme durante a interação.
    final orbit = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = gold.withValues(alpha: 0.14 + activity * 0.22);
    canvas.drawCircle(center, this.size * 0.78, orbit);

    // Ondas laterais (VU sutil); concentram-se quando ouvindo/processando.
    final base = this.size * 0.64;
    for (var i = 0; i < 3; i++) {
      final phase = reducedMotion ? 0.0 : t * 2 * math.pi * 2 + i * 0.9;
      final r = base + i * this.size * 0.10;
      final arc = (0.7 + 0.20 * math.sin(phase)) * (1.0 + activity * 0.55);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -0.55 - arc,
        arc * 2,
        false,
        wave,
      );
    }

    // Anel de energia concentrada durante o processamento/escuta.
    if (activity > 0) {
      final pulse = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = gold.withValues(alpha: 0.36 * activity);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: this.size * 0.62),
        -0.5 - math.pi * (0.55 + 0.45 * activity),
        math.pi * (0.5 + activity),
        false,
        pulse,
      );
    }

    // Partículas discretas (mais vivas durante interação).
    final particleCount = (7 + activity * 5).round();
    final particle = Paint()
      ..color = gold.withValues(alpha: 0.38 + activity * 0.3);
    for (var i = 0; i < particleCount; i++) {
      final phase = reducedMotion ? 0.25 * i : (t * 2 * math.pi + i * 1.7);
      final angle = i * 1.256 + phase * 0.4;
      final dist =
          this.size * (0.74 + 0.11 * math.sin(phase) + activity * 0.06);
      final p = Offset(
        center.dx + dist * math.cos(angle),
        center.dy + dist * math.sin(angle) * 0.7,
      );
      canvas.drawCircle(p, 1.8 + activity * 0.8, particle);
    }
  }

  @override
  bool shouldRepaint(_DjProAmbientPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.reducedMotion != reducedMotion ||
      oldDelegate.size != size ||
      oldDelegate.activity != activity ||
      oldDelegate.listening != listening;
}

/// Presença do DJ PRO AI no cabeçalho: ponto verde + "Online", na mesma linha
/// e encostados à direita, exatamente como na referência oficial
/// (`DJ PRO AI_ Assistente Dourado Futurista-2`).
///
/// A versão anterior empilhava "DJ PRO AI" e "Online", o que fazia o estado
/// viver embaixo do nome em vez de fechar a faixa à direita.
class DjProOnlineIndicator extends StatelessWidget {
  const DjProOnlineIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      label: 'Online',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.success,
              boxShadow: [
                BoxShadow(
                  color: AppColors.success,
                  blurRadius: 6,
                  spreadRadius: 0.5,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            'Online',
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.15,
              letterSpacing: 0.1,
              color: AppColors.white.withValues(alpha: 0.82),
            ),
          ),
        ],
      ),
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
          Text('DJ PRO AI processando…', style: AppTextStyles.bodyMedium),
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
          'Nenhum plano de sessão ainda. Envie uma mensagem no DJ PRO AI.',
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
          'Nenhum contexto de sessão ainda. Envie uma mensagem no DJ PRO AI.',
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
/// C5.6 — minimal, discreet header shown only while the conversation is
/// active: "DJ PRO AI" identification + the clear-conversation action. It
/// replaces the big hero (108px avatar) so the chat gets all vertical space.
class _PlayConversationHeader extends StatelessWidget {
  const _PlayConversationHeader({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'DJ PRO AI',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.white.withValues(alpha: 0.85),
              ),
            ),
          ),
          Tooltip(
            message: 'Limpar conversa',
            child: IconButton(
              onPressed: onClear,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline, size: 18),
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}

/// C5.6 — small, discreet version of the approved avatar (same asset, same
/// BoxFit.contain, subtle golden glow) shown beside the DJ PRO AI replies
/// during the conversation. No new animation; the identity is untouched.
class _DjProMiniAvatar extends StatelessWidget {
  const _DjProMiniAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.16),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      padding: const EdgeInsets.all(2),
      child: Image.asset(
        'assets/agenda/dj_pro_ai.png',
        fit: BoxFit.contain,
        gaplessPlayback: true,
        excludeFromSemantics: true,
      ),
    );
  }
}

class PlayWorkspacePanel extends StatefulWidget {
  const PlayWorkspacePanel({
    super.key,
    required this.capabilities,
    this.controller,
    this.quoteSummaryPort,
    this.revenueForecastPort,
    this.moduleQueryPort,
    this.agendaTools,
    this.agendaActions,
    this.agentCore,
    this.generatedImageSaver,
    this.generatedImageInbox,
    this.aiConsentDestination,
    this.modelOrchestrator,
    this.photoPicker,
    this.photoStore,
    this.photoIngest,
    this.photoIdGenerator,
    this.speechPort,
    this.voiceOutput,
    this.voiceReplies,
    this.onActiveConversationChanged,
    this.userName,
    this.now,
  });

  final AssistantCapabilities capabilities;
  final PlayConversationController? controller;
  final PlayQuoteSummaryPort? quoteSummaryPort;
  final PlayRevenueForecastPort? revenueForecastPort;
  final PlayModuleQueryPort? moduleQueryPort;
  final PlayAgendaToolPort? agendaTools;

  /// CAMADA 2 — optional Agenda mutation port. Null keeps the panel read-only.
  final PlayAgendaActionPort? agendaActions;

  /// FASE 1 — optional Agent Core bridge. Null keeps the legacy pipeline.
  final AgentCoreConversation? agentCore;

  /// IMG-1 — optional gravação da imagem gerada. Null esconde o botão "Salvar".
  final PlayGeneratedImageSaver? generatedImageSaver;

  /// IMG-1 — canal por onde as imagens geradas no turno chegam à conversa.
  ///
  /// Precisa ser a **mesma instância** entregue ao handler `generate_image` no
  /// composition root; é o que faz a imagem gerada dentro do Agent Core
  /// aparecer na mensagem certa do chat.
  final PlayGeneratedImageInbox? generatedImageInbox;

  final PlayAiConsentDestination? aiConsentDestination;
  final PlayModelOrchestrator? modelOrchestrator;
  final PlayLocalPhotoPickerPort? photoPicker;
  final PlayLocalPhotoStorePort? photoStore;
  final PlayLocalPhotoIngestService? photoIngest;
  final PlayLocalPhotoIdGenerator? photoIdGenerator;
  final PlayLocalSpeechPort? speechPort;

  /// Voz de resposta (TTS). Null mantém o DJ PRO AI só no texto.
  final PlayVoiceOutput? voiceOutput;

  /// Preferência de fala controlada pelo cabeçalho. Null = falar (default).
  final ValueListenable<bool>? voiceReplies;

  /// C5.6 — reports the empty ↔ active conversation transition so the host
  /// (PlayPage) can switch to a minimal header once the chat starts.
  final ValueChanged<bool>? onActiveConversationChanged;

  /// Nome já cadastrado usado na saudação curta da abertura. Null mantém a
  /// saudação sem nome.
  final String? userName;

  /// Relógio usado pela saudação da abertura. Null usa `DateTime.now()`.
  ///
  /// Existe como costura de teste: a saudação canônica segue a faixa horária
  /// ("Bom dia" / "Boa tarde" / "Boa noite"), então um harness de captura que
  /// dependa de `DateTime.now()` muda de imagem conforme a hora da execução.
  /// Passar um instante fixo deixa a captura determinística sem alterar a
  /// produção — em produção o campo fica nulo e a saudação segue o relógio.
  final DateTime? now;

  @override
  State<PlayWorkspacePanel> createState() => _PlayWorkspacePanelState();
}

class _PlayWorkspacePanelState extends State<PlayWorkspacePanel>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final PlayConversationController _controller;
  late final TextEditingController _composer;
  late final FocusNode _composerFocus;
  final _scroll = ScrollController();
  String? _appliedSpeechEditSessionId;

  /// Despertar finito do avatar vivo na conversa: cada transição real de
  /// estado (ouvir/processar/responder) dispara um pulso curto e autoterminável.
  /// Respeita reduced motion, é descartado em dispose e não gera loop em
  /// repouso (pumpAndSettle-friendly).
  late final AnimationController _avatarWake;
  _DjProAvatarInteraction _lastAvatarInteraction = _DjProAvatarInteraction.idle;

  /// C5.6 — remembers the last reported empty ↔ active transition so the
  /// host is notified only when the state actually changes.
  bool _lastConversationActive = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _avatarWake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _composer = TextEditingController();
    _composerFocus = FocusNode();
    _controller = widget.controller ??
        PlayConversationController(
          capabilities: widget.capabilities,
          quoteSummaryPort: widget.quoteSummaryPort,
          revenueForecastPort: widget.revenueForecastPort,
          moduleQueryPort: widget.moduleQueryPort,
          agendaTools: widget.agendaTools,
          agendaActions: widget.agendaActions,
          agentCore: widget.agentCore,
          generatedImageInbox: widget.generatedImageInbox,
          aiConsentDestination: widget.aiConsentDestination,
          modelOrchestrator: widget.modelOrchestrator,
          photoPicker: widget.photoPicker,
          photoStore: widget.photoStore,
          photoIngest: widget.photoIngest,
          photoIdGenerator: widget.photoIdGenerator,
          speechPort: widget.speechPort,
          voiceOutput: widget.voiceOutput,
          voiceRepliesEnabled: widget.voiceReplies?.value ?? true,
        );
    // O controle de voz vive no cabeçalho (PlayPage); o painel só aplica a
    // preferência — assim a fala e a UI nunca divergem.
    widget.voiceReplies?.addListener(_onVoiceRepliesChanged);
    _lastConversationActive =
        _controller.messages.isNotEmpty || _controller.isSending;
    _controller.addListener(_onChanged);
  }

  /// Estado real de interação do avatar, derivado da conversa viva.
  _DjProAvatarInteraction get _avatarInteraction {
    final s = _controller.speechStatus;
    if (s == PlayLocalSpeechUiStatus.listening) {
      return _DjProAvatarInteraction.listening;
    }
    if (s == PlayLocalSpeechUiStatus.requestingPermission ||
        s == PlayLocalSpeechUiStatus.processingFinalResult) {
      return _DjProAvatarInteraction.processing;
    }
    if (_controller.isSending) return _DjProAvatarInteraction.processing;
    final msgs = _controller.messages;
    if (msgs.isNotEmpty && msgs.last.role == PlayMessageRole.play) {
      return _DjProAvatarInteraction.responding;
    }
    return _DjProAvatarInteraction.idle;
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
    // Avatar vivo: um pulso curto e finito a cada transição real de estado.
    final next = _avatarInteraction;
    if (next != _lastAvatarInteraction) {
      _lastAvatarInteraction = next;
      if (!MediaQuery.disableAnimationsOf(context)) {
        _avatarWake.forward(from: 0);
      }
    }
    _notifyConversationActivity();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      // C5.6 — smooth scroll: the conversation rises naturally instead of
      // jumping. Reduced motion falls back to an instant jump.
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(target);
        return;
      }
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// C5.6 — reports the empty ↔ active conversation transition (first
  /// message, voice capture, or clear conversation).
  void _notifyConversationActivity() {
    final active = _controller.messages.isNotEmpty || _controller.isSending;
    if (active == _lastConversationActive) return;
    _lastConversationActive = active;
    widget.onActiveConversationChanged?.call(active);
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

  void _onVoiceRepliesChanged() {
    _controller.setVoiceRepliesEnabled(widget.voiceReplies?.value ?? true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.voiceReplies?.removeListener(_onVoiceRepliesChanged);
    _avatarWake.dispose();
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

  /// Sugestão rápida do estado vazio: entra pelo MESMO caminho do composer
  /// (`_send`), sem atalho paralelo nem regra nova.
  Future<void> _sendSuggestion(String text) async {
    if (_controller.isSending) return;
    _composer.text = text;
    _composer.selection = TextSelection.collapsed(offset: text.length);
    await _send();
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

  /// C5.7 — microfone integrado: ao tocar de novo durante a captura a
  /// gravação é encerrada silenciosamente (sem botão "Cancelar fala").
  Future<void> _onMicTap() async {
    if (_controller.speechStatus == PlayLocalSpeechUiStatus.listening) {
      await _controller.cancelLocalSpeech();
      return;
    }
    await _startSpeech();
  }

  /// C5.7 — a seta de envio durante a captura: encerra, transcreve e envia o
  /// texto transcrito. Gravação vazia não envia — o composer mostra
  /// "Nenhuma fala detectada." e permanece pronto para nova tentativa.
  Future<void> _sendWhileListening() async {
    if (_controller.speechStatus != PlayLocalSpeechUiStatus.listening) return;
    final text = await _controller.finishLocalSpeechForSend();
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) return;
    _composer.clear();
    await _controller.send(text);
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 1024;
    final medium = width >= 800 && width < 1024;
    final conversation = _buildConversation();
    // C5.5 — a normal conversation is a single chat screen: the diagnostic
    // panels/abas are only restored when canPlayDiagnosticSurfaces is
    // explicitly enabled (tests / debug builds). With the flag off the
    // conversation always fills the page and the composer stays fixed at the
    // bottom — no second experience, no navigation.
    if (!widget.capabilities.canPlayDiagnosticSurfaces) {
      return conversation;
    }
    final panels = _buildPanels();

    if (wide) {
      final isEmptyState =
          _controller.messages.isEmpty && !_controller.isSending;
      // Estado vazio: experiência centralizada, sem painel direito vazio.
      // O espaço negativo é parte do design premium.
      if (isEmptyState) {
        return conversation;
      }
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
    final hasConversation = msgs.isNotEmpty || sending;
    final showClearOnly = !hasConversation && _controller.isSpeechBusy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // C5.6 — once the conversation starts the big hero disappears and a
        // minimal, discreet header ("DJ PRO AI" + clear) takes its place,
        // freeing vertical space for the chat. The approved initial screen
        // (PlayEmptyState) is untouched.
        if (hasConversation)
          _PlayConversationHeader(onClear: _controller.clearConversation)
        else if (showClearOnly)
          Align(
            alignment: Alignment.centerRight,
            child: Tooltip(
              message: 'Limpar conversa',
              child: IconButton(
                onPressed: _controller.clearConversation,
                icon: const Icon(Icons.delete_outline),
              ),
            ),
          ),
        const SizedBox(height: 4),
        Expanded(
          child: msgs.isEmpty && !sending
              ? PlayEmptyState(
                  speechStatus: _controller.speechStatus,
                  userName: widget.userName,
                  now: widget.now,
                  onSuggestion: (text) => unawaited(_sendSuggestion(text)),
                )
              : Center(
                  child: ConstrainedBox(
                    // C5.6 — centered conversation column (~860px) so the chat
                    // reads comfortably on widescreen monitors instead of
                    // hugging the left edge.
                    constraints: const BoxConstraints(maxWidth: 860),
                    child: SingleChildScrollView(
                      controller: _scroll,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final m in msgs)
                            PlayMessageBubble(
                              key: ValueKey(m.id),
                              message: m,
                              // C5.6 — a small, discreet avatar (same approved
                              // asset) sits beside the DJ PRO AI replies only.
                              leadingAvatar: m.role == PlayMessageRole.play
                                  ? const _DjProMiniAvatar()
                                  : null,
                              showDiagnosticSurfaces:
                                  widget.capabilities.canPlayDiagnosticSurfaces,
                              onEvidencePanelViewed:
                                  _controller.markEvidencePanelViewed,
                              onEvidenceItemExpanded:
                                  _controller.markEvidenceItemExpanded,
                              resolveEvidenceLink:
                                  _controller.resolveEvidenceLink,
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
                              onGuidedFollowUpSelected:
                                  _fillComposerFromFollowUp,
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
                                  ? () => _controller.discardBrokenMessagePhoto(
                                      m.id,
                                    )
                                  : null,
                              generatedImageSaver:
                                  widget.capabilities.canExecuteGenerateImage
                                  ? widget.generatedImageSaver
                                  : null,
                            ),
                        ],
                      ),
                    ),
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
                        TextButton(
                          onPressed:
                              sending ||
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
        ],
        if (widget.capabilities.canPlayFollowUpContinuity &&
            _controller.continuityBannerAnchor != null &&
            _controller.followUpAnchorPhase != PlayFollowUpAnchorPhase.none)
          PlayFollowUpContinuityBanner(
            anchor: _controller.continuityBannerAnchor!,
            phase: _controller.followUpAnchorPhase,
            cancelEnabled:
                !sending &&
                !_controller.isPhotoBusy &&
                !_controller.isSpeechBusy,
            onCancel: _controller.cancelFollowUpAnchor,
          ),
        if (hasConversation)
          Center(
            child: ConstrainedBox(
              // C5.6 — premium, centered composer (~760px) while the
              // conversation is active.
              constraints: const BoxConstraints(maxWidth: 760),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                  child: _buildComposer(sending),
                ),
              ),
            ),
          )
        else
          // Abertura: o MESMO enquadramento da conversa (margem, largura e
          // área segura), para o campo não encostar nas bordas nem no home
          // indicator. `viewPadding` evita compensação dupla com o teclado.
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  // Margem lateral da prancha: a pílula ocupa ~94% da largura
                  // da tela de referência (margens de 2,8% por lado), com um
                  // respiro maior embaixo para o campo não encostar no home
                  // indicator — na prancha o vazio abaixo da pílula é ~7% da
                  // altura.
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 40),
                  child: _buildComposer(sending),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildComposer(bool sending) {
    return PlayComposer(
      controller: _composer,
      focusNode: _composerFocus,
      onSend: _send,
      // C5.7 — a seta de envio conclui a captura: encerra, transcreve e envia.
      onSendWhileListening: _sendWhileListening,
      enabled:
          !sending && !_controller.isPhotoBusy && !_controller.isSpeechBusy,
      speechStatus: _controller.speechStatus,
      // C5.7 — feedback elegante integrado ao composer (gravação vazia,
      // permissão negada, etc.), nunca diagnóstico técnico.
      speechErrorMessage: _controller.speechErrorMessage,
      onMicTap:
          widget.capabilities.canPlayLocalSpeechInput &&
              widget.speechPort != null &&
              widget.speechPort!.isPlatformSupported
          ? () => unawaited(_onMicTap())
          : null,
      micEnabled: _controller.canStartLocalSpeech,
      onAttachPhoto: widget.capabilities.canPlayLocalPhotoAttach
          ? () => _controller.attachLocalPhoto()
          : null,
      attachPhotoLabel: _controller.draftPhotoAttachment == null
          ? 'Anexar foto'
          : 'Substituir foto',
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
    final ok = result!.status == PlayAuthorizedLocalExecutionStatus.completed;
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
  const PlayModelOutputIntegrityDebugPanel({super.key, required this.model});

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
