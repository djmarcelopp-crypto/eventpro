import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_text_styles.dart';
import '../../../../../core/widgets/app_card.dart';
import '../assistant_shell_types.dart';
import '../view_models/assistant_panel_view_models.dart';

/// Shared capability / status placeholders.
class AssistantCapabilityGuard extends StatelessWidget {
  const AssistantCapabilityGuard({
    super.key,
    required this.enabled,
    required this.child,
    this.capabilityName = 'recurso',
  });

  final bool enabled;
  final Widget child;
  final String capabilityName;

  @override
  Widget build(BuildContext context) {
    if (enabled) return child;
    return Center(
      child: AppCard(
        child: Text(
          'Seção indisponível — $capabilityName desabilitado.',
          style: AppTextStyles.bodyMedium,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class AssistantStatusBanner extends StatelessWidget {
  const AssistantStatusBanner({super.key, required this.status, this.demoMode});

  final AssistantShellStatus status;
  final bool? demoMode;

  @override
  Widget build(BuildContext context) {
    final text = switch (status) {
      AssistantShellStatus.loading => 'Carregando experiência…',
      AssistantShellStatus.partial => 'Dados parciais — algumas seções off.',
      AssistantShellStatus.empty => 'Nenhum painel com dados.',
      AssistantShellStatus.error => 'Falha ao carregar a experiência.',
      AssistantShellStatus.unavailable => 'Assistente Experience indisponível.',
      AssistantShellStatus.ready => demoMode == true ? 'Demo mode ativo' : null,
      AssistantShellStatus.initial => null,
    };
    if (text == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        color: AppColors.surfaceVariant,
        child: Text(text, style: AppTextStyles.bodyMedium),
      ),
    );
  }
}

class PriorityBadge extends StatelessWidget {
  const PriorityBadge({super.key, required this.priority});

  final String priority;

  @override
  Widget build(BuildContext context) {
    final color = switch (priority.toLowerCase()) {
      'critical' => AppColors.error,
      'high' => AppColors.warning,
      'low' => AppColors.secondaryText,
      _ => AppColors.primary,
    };
    return Semantics(
      label: 'Prioridade $priority',
      child: Chip(
        label: Text(priority.toUpperCase(), style: AppTextStyles.titleSmall),
        backgroundColor: color.withValues(alpha: 0.2),
        side: BorderSide(color: color),
      ),
    );
  }
}

class SeverityBadge extends StatelessWidget {
  const SeverityBadge({super.key, required this.severity});

  final String severity;

  @override
  Widget build(BuildContext context) {
    return PriorityBadge(priority: severity);
  }
}

class ConfidenceBadge extends StatelessWidget {
  const ConfidenceBadge({super.key, required this.confidence});

  final String confidence;

  @override
  Widget build(BuildContext context) {
    return PriorityBadge(priority: confidence);
  }
}

class FrequencyBadge extends StatelessWidget {
  const FrequencyBadge({super.key, required this.frequency});

  final String frequency;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(frequency, style: AppTextStyles.titleSmall),
      backgroundColor: AppColors.surfaceVariant,
    );
  }
}

class OverviewPanel extends StatelessWidget {
  const OverviewPanel({super.key, required this.overview});

  final OverviewViewModel overview;

  @override
  Widget build(BuildContext context) {
    final cards = <(String, String)>[
      ('Resumo Executivo', overview.executiveSummary),
      ('Alertas Críticos', '${overview.criticalAlertsCount}'),
      ('Principal Recomendação', overview.primaryRecommendation),
      ('Saúde', overview.healthSummary),
      ('Sessão Atual', overview.sessionLabel),
      ('Padrões Recentes', overview.recentPatterns),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 800;
        return GridView.count(
          crossAxisCount: wide ? 3 : (constraints.maxWidth >= 600 ? 2 : 1),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: wide ? 1.6 : 2.2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (final c in cards)
              Semantics(
                label: '${c.$1}: ${c.$2}',
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.$1, style: AppTextStyles.titleSmall),
                      const SizedBox(height: 8),
                      Expanded(
                        child: Text(
                          c.$2.isEmpty ? '—' : c.$2,
                          style: AppTextStyles.bodyMedium,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
