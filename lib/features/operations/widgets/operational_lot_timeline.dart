import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/brazilian_date_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../models/lot_movement.dart';
import '../models/lot_movement_kind.dart';
import '../models/lot_team_member.dart';
import '../models/operational_lot_history_entry.dart';
import '../models/operational_lot_status.dart';
import '../providers/lot_children_providers.dart';
import '../providers/lot_movements_provider.dart';
import '../providers/operational_lot_detail_provider.dart';
import '../providers/operational_lot_history_provider.dart';

/// Premium representation of the operational flow of a lot.
///
/// The lot status is the source of truth for the step states; real registered
/// movements (SAÍDA/CHEGADA) are mirrored as additional rows with their
/// timestamp and vehicle plate, and the RETORNO step shows the return time.
/// The UI never changes status by itself (actions go through the services).
///
/// Below the steps the card shows the HISTÓRICO block, built from the data the
/// module already persists (status changes, movements and checkpoints through
/// [operationalLotHistoryProvider]) plus the lot creation record. Nothing is
/// invented here — only existing, persisted data is displayed.
class OperationalLotTimeline extends ConsumerWidget {
  const OperationalLotTimeline({super.key, required this.lotId});

  final String lotId;

  static const List<(OperationalLotStatus, String)> _steps = [
    (OperationalLotStatus.planned, 'PLANEJADO'),
    (OperationalLotStatus.preparing, 'SEPARAÇÃO'),
    (OperationalLotStatus.ready, 'CONFERÊNCIA'),
    (OperationalLotStatus.inOperation, 'EM OPERAÇÃO'),
    (OperationalLotStatus.returning, 'RETORNO'),
    (OperationalLotStatus.review, 'CONFERÊNCIA DE RETORNO'),
    (OperationalLotStatus.finalized, 'FINALIZADO'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lot = ref.watch(operationalLotDetailProvider(lotId)).value;
    final movements =
        ref.watch(lotMovementsProvider(lotId)).value ?? const <LotMovement>[];
    final vehicles = ref.watch(lotVehiclesProvider(lotId)).value ?? const [];

    final status = lot?.status;
    final departure = _movementOf(movements, LotMovementKind.departure);
    final arrival = _movementOf(movements, LotMovementKind.arrival);
    final returning = _movementOf(movements, LotMovementKind.returning);

    String? plateFor(LotMovement movement) {
      if (movement.lotVehicleId == null) {
        return null;
      }
      for (final vehicle in vehicles) {
        if (vehicle.id == movement.lotVehicleId) {
          return vehicle.plate;
        }
      }
      return null;
    }

    final currentIndex = status == OperationalLotStatus.cancelled
        ? -1
        : _steps.indexWhere((step) => step.$1 == status);

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (status == OperationalLotStatus.cancelled)
            const _CancelledBanner()
          else
            for (var i = 0; i < _steps.length; i++) ...[
              if (i > 0) _Connector(active: i <= currentIndex),
              _TimelineStep(
                label: _steps[i].$2,
                state: _stepState(i, currentIndex),
                subtitle:
                    _steps[i].$1 == OperationalLotStatus.returning &&
                        returning != null
                    ? _timeOf(returning)
                    : null,
              ),
              if (_steps[i].$1 == OperationalLotStatus.ready &&
                  departure != null) ...[
                _Connector(active: true),
                _MovementRow(
                  kind: LotMovementKind.departure,
                  time: _timeOf(departure),
                  plate: plateFor(departure),
                ),
              ],
              if (_steps[i].$1 == OperationalLotStatus.ready &&
                  arrival != null) ...[
                _Connector(active: true),
                _MovementRow(
                  kind: LotMovementKind.arrival,
                  time: _timeOf(arrival),
                  plate: plateFor(arrival),
                ),
              ],
            ],
          const SizedBox(height: 18),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 14),
          Text(
            'HISTÓRICO',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 10),
          _LotHistory(lotId: lotId, lotCreatedAt: lot?.createdAt),
        ],
      ),
    );
  }

  static LotMovement? _movementOf(
    List<LotMovement> movements,
    LotMovementKind kind,
  ) {
    for (final movement in movements) {
      if (movement.kind == kind) {
        return movement;
      }
    }
    return null;
  }

  static String _timeOf(LotMovement movement) {
    final local = movement.occurredAt.toLocal();
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static _StepState _stepState(int index, int currentIndex) {
    if (index < currentIndex) {
      return _StepState.done;
    }
    if (index == currentIndex) {
      return _StepState.current;
    }
    return _StepState.pending;
  }
}

enum _StepState { done, current, pending }

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.label,
    required this.state,
    this.subtitle,
  });

  final String label;
  final _StepState state;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final (color, icon, prefix) = switch (state) {
      _StepState.done => (AppColors.success, Icons.check_rounded, '✓'),
      _StepState.current => (AppColors.primary, Icons.circle, '●'),
      _StepState.pending => (
        AppColors.white.withValues(alpha: 0.35),
        Icons.circle_outlined,
        '○',
      ),
    };

    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Text(
            prefix,
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 13,
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            subtitle == null ? label : '$label — $subtitle',
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 13,
              fontWeight: state == _StepState.pending
                  ? FontWeight.w500
                  : FontWeight.w700,
              color: state == _StepState.pending
                  ? AppColors.white.withValues(alpha: 0.45)
                  : color,
              letterSpacing: 0.8,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Extra timeline row for a registered movement (SAÍDA/CHEGADA) with its
/// timestamp and the involved vehicle plate when available.
class _MovementRow extends StatelessWidget {
  const _MovementRow({required this.kind, required this.time, this.plate});

  final LotMovementKind kind;
  final String time;
  final String? plate;

  @override
  Widget build(BuildContext context) {
    final color = switch (kind) {
      LotMovementKind.departure => AppColors.primary,
      LotMovementKind.arrival => AppColors.warning,
      LotMovementKind.returning => AppColors.success,
    };

    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Icon(
            kind == LotMovementKind.departure
                ? Icons.arrow_upward_rounded
                : Icons.arrow_downward_rounded,
            size: 14,
            color: color,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            '${kind.label.toUpperCase()} — $time${plate == null ? '' : ' · $plate'}',
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 13.5, top: 2, bottom: 2),
      child: Container(
        width: 2,
        height: 14,
        color: active
            ? AppColors.success.withValues(alpha: 0.5)
            : AppColors.border,
      ),
    );
  }
}

class _CancelledBanner extends StatelessWidget {
  const _CancelledBanner();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.block, size: 18, color: AppColors.error),
        const SizedBox(width: 10),
        Text(
          'LOTE CANCELADO',
          style: AppTextStyles.titleSmall.copyWith(
            color: AppColors.error,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

/// HISTÓRICO — aggregated audit trail of the lot.
///
/// Consumes [operationalLotHistoryProvider] (status changes + movements +
/// checkpoints, already persisted) and prepends the lot creation record taken
/// from `OperationalLot.createdAt`. Rows are ordered chronologically; the
/// responsible name is resolved from the lot team snapshot when available.
class _LotHistory extends ConsumerWidget {
  const _LotHistory({required this.lotId, this.lotCreatedAt});

  final String lotId;
  final DateTime? lotCreatedAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(operationalLotHistoryProvider(lotId));
    final team =
        ref.watch(lotTeamMembersProvider(lotId)).value ??
        const <LotTeamMember>[];

    String? responsibleName(String? teamMemberId) {
      if (teamMemberId == null) {
        return null;
      }
      for (final member in team) {
        if (member.teamMemberId == teamMemberId) {
          return member.name;
        }
      }
      return null;
    }

    return historyAsync.when(
      loading: () => Text(
        'Carregando histórico…',
        style: AppTextStyles.caption.copyWith(color: AppColors.secondaryText),
      ),
      error: (error, _) => Text(
        'Erro ao carregar o histórico.',
        style: AppTextStyles.caption.copyWith(color: AppColors.error),
      ),
      data: (entries) {
        final rows = <_HistoryRowData>[
          if (lotCreatedAt != null)
            _HistoryRowData(
              key: 'created',
              icon: Icons.add_circle_outline_rounded,
              label: 'Lote criado',
              occurredAt: lotCreatedAt!,
              color: AppColors.primary,
            ),
          for (final entry in entries)
            _HistoryRowData(
              key: entry.sourceId ?? '${entry.kind.name}_${entry.occurredAt}',
              icon: _historyIcon(entry.kind),
              label: entry.description,
              occurredAt: entry.occurredAt,
              color: _historyColor(entry.kind),
              responsible: responsibleName(entry.responsibleTeamMemberId),
            ),
        ]..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));

        if (rows.isEmpty) {
          return Text(
            'Nenhum evento registrado.',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          );
        }

        return Column(
          key: const Key('operational_lot_history_list'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final row in rows) _HistoryRow(data: row),
          ],
        );
      },
    );
  }
}

/// Display model of one HISTÓRICO row.
class _HistoryRowData {
  const _HistoryRowData({
    required this.key,
    required this.icon,
    required this.label,
    required this.occurredAt,
    required this.color,
    this.responsible,
  });

  final String key;
  final IconData icon;
  final String label;
  final DateTime occurredAt;
  final Color color;
  final String? responsible;
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.data});

  final _HistoryRowData data;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: Key('operational_lot_history_${data.key}'),
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(data.icon, size: 14, color: data.color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 12,
                    color: AppColors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data.responsible == null
                      ? _historyTimestamp(data.occurredAt)
                      : '${_historyTimestamp(data.occurredAt)} · '
                            '${data.responsible}',
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 11,
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

IconData _historyIcon(OperationalLotHistoryEventKind kind) {
  return switch (kind) {
    OperationalLotHistoryEventKind.statusChange => Icons.swap_horiz_rounded,
    OperationalLotHistoryEventKind.movement => Icons.local_shipping_outlined,
    OperationalLotHistoryEventKind.checkpoint => Icons.flag_outlined,
  };
}

Color _historyColor(OperationalLotHistoryEventKind kind) {
  return switch (kind) {
    OperationalLotHistoryEventKind.statusChange => AppColors.primary,
    OperationalLotHistoryEventKind.movement => AppColors.warning,
    OperationalLotHistoryEventKind.checkpoint => AppColors.success,
  };
}

String _historyTimestamp(DateTime value) {
  final local = value.toLocal();
  final date = BrazilianDateFormat.format(local);
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$date às $hour:$minute';
}
