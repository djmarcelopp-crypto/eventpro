import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../models/lot_movement.dart';
import '../models/lot_movement_kind.dart';
import '../models/operational_lot_status.dart';
import '../providers/lot_children_providers.dart';
import '../providers/lot_movements_provider.dart';
import '../providers/operational_lot_detail_provider.dart';

/// Premium representation of the operational flow of a lot.
///
/// The lot status is the source of truth for the step states; real registered
/// movements (SAÍDA/CHEGADA) are mirrored as additional rows with their
/// timestamp and vehicle plate, and the RETORNO step shows the return time.
/// The UI never changes status by itself (actions go through the services).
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
                subtitle: _steps[i].$1 == OperationalLotStatus.returning &&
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
      _StepState.done => (
        AppColors.success,
        Icons.check_rounded,
        '✓',
      ),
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
  const _MovementRow({
    required this.kind,
    required this.time,
    this.plate,
  });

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
