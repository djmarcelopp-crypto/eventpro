import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/formatting/brazilian_date_format.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_icons.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_header_action.dart';
import '../../core/widgets/feedback/app_error_state.dart';
import '../../core/widgets/feedback/app_loading_state.dart';
import '../../core/widgets/feedback/app_snackbar.dart';
import '../contracts/pdf/models/contract_pdf_export_result.dart';
import 'models/lot_team_member.dart';
import 'models/operational_lot.dart';
import 'pdf/providers/operational_checklist_pdf_actions_controller.dart';
import 'providers/lot_children_providers.dart';
import 'providers/operational_lot_detail_provider.dart';
import 'widgets/operational_lot_actions_bar.dart';
import 'widgets/operational_lot_detail_sections.dart';
import 'widgets/operational_lot_page_header.dart';
import 'widgets/operational_lot_pending_section.dart';
import 'widgets/operational_lot_progress_section.dart';
import 'widgets/operational_lot_status_chip.dart';
import 'widgets/operational_lot_timeline.dart';

/// Premium detail screen of a LOTE OPERACIONAL — a "CENTRAL DE OPERAÇÕES".
///
/// Desktop/Mac shows two columns (left: header/timeline/conference/checklist;
/// right: pending/progress/actions/team/vehicles/movements). On narrow
/// surfaces the sections stack vertically. No horizontal overflow.
class OperationalLotDetailScreen extends ConsumerWidget {
  const OperationalLotDetailScreen({super.key, required this.lotId});

  final String lotId;

  static const _maxContentWidth = 1200.0;
  static const _twoColumnsBreakpoint = 1000.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Mantém o controller de PDF vivo enquanto a ficha está montada (padrão
    // autoDispose do módulo de contratos): a geração é assíncrona.
    ref.watch(operationalChecklistPdfActionsControllerProvider(lotId));

    final lotAsync = ref.watch(operationalLotDetailProvider(lotId));

    return Scaffold(
      appBar: OperationalLotPageHeader(
        count: 0,
        onBack: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go(AppRoutes.dashboard);
          }
        },
        actions: [
          AppHeaderAction(
            key: const Key('operational_lot_pdf_button'),
            glyph: AppIconGlyph.pdf,
            tooltip: 'Gerar checklist PDF',
            onPressed: () => _generateChecklistPdf(context, ref),
          ),
        ],
      ),
      body: lotAsync.when(
        loading: () => const AppLoadingState(),
        error: (error, _) => AppErrorState(
          message: '$error',
          onRetry: () => ref
              .read(operationalLotDetailProvider(lotId).notifier)
              .reload(),
        ),
        data: (lot) => LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= _twoColumnsBreakpoint;
            return ListView(
              key: const Key('operational_lot_detail_scroll'),
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _maxContentWidth,
                    ),
                    child: wide
                        ? _buildWideColumns(lotId: lotId, lot: lot)
                        : _buildStacked(lotId: lotId, lot: lot),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Genera e exporta o PDF operacional do checklist a partir dos dados reais
  /// do lote (via controller → service → repositories). O PDF nunca altera o
  /// lote: é uma fotografia do estado atual.
  Future<void> _generateChecklistPdf(BuildContext context, WidgetRef ref) async {
    final result = await ref
        .read(operationalChecklistPdfActionsControllerProvider(lotId).notifier)
        .generateAndExport();

    if (!context.mounted) {
      return;
    }

    switch (result.status) {
      case ContractPdfExportStatus.success:
        AppSnackbar.show(
          'Checklist PDF salvo com sucesso.',
          tone: AppSnackbarTone.success,
        );
      case ContractPdfExportStatus.cancelled:
        break;
      case ContractPdfExportStatus.failed:
        AppSnackbar.show(
          'Não foi possível gerar o PDF do checklist.',
          tone: AppSnackbarTone.error,
        );
    }
  }

  Widget _buildWideColumns({required String lotId, required OperationalLot lot}) {
    const gap = 16.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _HeaderCard(lotId: lotId, lot: lot),
              const SizedBox(height: gap),
              OperationalLotTimeline(lotId: lotId),
              const SizedBox(height: gap),
              OperationalLotEquipmentSection(lotId: lotId),
              const SizedBox(height: gap),
              OperationalLotChecklistSection(lotId: lotId),
            ],
          ),
        ),
        const SizedBox(width: gap),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OperationalLotPendingSection(lotId: lotId),
              const SizedBox(height: gap),
              OperationalLotProgressSection(lotId: lotId),
              const SizedBox(height: gap),
              OperationalLotActionsBar(lotId: lotId),
              const SizedBox(height: gap),
              OperationalLotTeamSection(lotId: lotId),
              const SizedBox(height: gap),
              OperationalLotVehiclesSection(lotId: lotId),
              const SizedBox(height: gap),
              OperationalLotMovementsSection(lotId: lotId),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStacked({required String lotId, required OperationalLot lot}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeaderCard(lotId: lotId, lot: lot),
        const SizedBox(height: 16),
        OperationalLotTimeline(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotPendingSection(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotProgressSection(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotActionsBar(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotEquipmentSection(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotChecklistSection(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotTeamSection(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotVehiclesSection(lotId: lotId),
        const SizedBox(height: 16),
        OperationalLotMovementsSection(lotId: lotId),
      ],
    );
  }
}

class _HeaderCard extends ConsumerWidget {
  const _HeaderCard({required this.lotId, required this.lot});

  final String lotId;
  final OperationalLot lot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(lotTeamMembersProvider(lotId)).value ?? const [];

    LotTeamMember? responsible;
    for (final member in team) {
      if (member.isResponsible) {
        responsible = member;
        break;
      }
    }

    return AppCard(
      key: const Key('operational_lot_detail_header'),
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  lot.number,
                  style: AppTextStyles.headlineMedium.copyWith(fontSize: 26),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              OperationalLotStatusChip(status: lot.status),
            ],
          ),
          if (lot.eventName != null) ...[
            const SizedBox(height: 12),
            Text(
              lot.eventName!,
              style: AppTextStyles.titleMedium,
            ),
          ],
          const SizedBox(height: 6),
          Text(
            _infoLine(lot),
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(
                Icons.person_outline,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'RESPONSÁVEL',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.white.withValues(alpha: 0.7),
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  responsible?.name ?? 'Não definido',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.mutedWhite,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _infoLine(OperationalLot lot) {
    final parts = <String>[
      if (lot.clientName != null) lot.clientName!,
      if (lot.eventDate != null)
        BrazilianDateFormat.format(lot.eventDate!.toLocal()),
      if (lot.venueName != null) lot.venueName!,
    ];
    return parts.isEmpty ? '' : parts.join(' • ');
  }
}
