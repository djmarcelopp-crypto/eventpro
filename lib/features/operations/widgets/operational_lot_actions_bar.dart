import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/text_input_masks.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_date_field.dart';
import '../../../core/widgets/feedback/app_snackbar.dart';
import '../models/lot_movement_kind.dart';
import '../models/lot_movement_operation_result.dart';
import '../models/lot_vehicle.dart';
import '../models/operational_lot.dart';
import '../models/operational_lot_status.dart';
import '../providers/lot_children_providers.dart';
import '../providers/lot_equipment_items_controller.dart';
import '../providers/lot_movements_provider.dart';
import '../providers/operational_lot_detail_provider.dart';
import '../providers/operations_clock_provider.dart';

/// State-intelligent action bar of the lot detail.
///
/// Every action calls an existing service through the provider layer — the
/// transition matrix (FASE 3A) is the single source of truth for status
/// changes and the movement service records departures/arrivals/returns. No
/// new transition is invented here.
class OperationalLotActionsBar extends ConsumerStatefulWidget {
  const OperationalLotActionsBar({super.key, required this.lotId});

  final String lotId;

  @override
  ConsumerState<OperationalLotActionsBar> createState() =>
      _OperationalLotActionsBarState();
}

class _OperationalLotActionsBarState
    extends ConsumerState<OperationalLotActionsBar> {
  bool _busy = false;

  Future<void> _transition(OperationalLotStatus to) async {
    setState(() => _busy = true);
    final result = await ref
        .read(operationalLotDetailProvider(widget.lotId).notifier)
        .transition(to);
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (result.isSuccess) {
      AppSnackbar.success('Status atualizado: ${to.label}');
    } else {
      AppSnackbar.error(
        result.message ?? 'Não foi possível atualizar o status.',
      );
    }
  }

  Future<void> _cancel() async {
    if (!await _confirmCancel()) {
      return;
    }
    if (!mounted) {
      return;
    }
    setState(() => _busy = true);
    final result = await ref
        .read(operationalLotDetailProvider(widget.lotId).notifier)
        .cancel();
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    if (result.isSuccess) {
      AppSnackbar.success('Lote cancelado.');
    } else {
      AppSnackbar.error(
        result.message ?? 'Não foi possível cancelar o lote.',
      );
    }
  }

  /// Confirms the irreversible cancellation. The domain rule for *which*
  /// states may be cancelled stays in [OperationalLotStatusTransitions] —
  /// this dialog only prevents an accidental tap.
  Future<bool> _confirmCancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            'Cancelar lote?',
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.error),
          ),
          content: const Text(
            'Esta operação não poderá ser desfeita.',
            style: TextStyle(color: AppColors.white),
          ),
          actions: [
            TextButton(
              key: const Key('operational_lot_cancel_dialog_dismiss'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('CANCELAR'),
            ),
            FilledButton(
              key: const Key('operational_lot_cancel_dialog_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: AppColors.white,
              ),
              child: const Text('CONFIRMAR CANCELAMENTO'),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  /// Warns before registering a departure when unchecked equipment exists.
  /// The domain allows the departure anyway — the UI only informs, it never
  /// invents a blocking rule.
  Future<bool> _confirmDepartureWithPending() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            'ATENÇÃO',
            style: AppTextStyles.titleMedium.copyWith(color: AppColors.warning),
          ),
          content: const Text(
            'Existem itens ainda não conferidos.\n\n'
            'Deseja registrar a saída mesmo assim?',
            style: TextStyle(color: AppColors.white),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const Key('operational_lot_departure_pending_confirm'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.background,
              ),
              child: const Text('Registrar saída'),
            ),
          ],
        );
      },
    );
    return confirmed == true;
  }

  Future<void> _openMovementDialog(LotMovementKind kind) async {
    final vehicles = ref.read(lotVehiclesProvider(widget.lotId)).value ?? [];
    final lotHasVehicles = vehicles.isNotEmpty;

    if (kind == LotMovementKind.departure &&
        _hasUncheckedEquipment() &&
        !await _confirmDepartureWithPending()) {
      return;
    }
    if (!mounted) {
      return;
    }

    if (!lotHasVehicles) {
      setState(() => _busy = true);
      final result = await _registerMovement(kind, lotVehicleId: null);
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      _reportMovementResult(kind, result);
      return;
    }

    final now = ref.read(operationsClockProvider)();
    final result =
        await showDialog<
          ({String? vehicleId, DateTime? occurredAt, String? notes})
        >(
          context: context,
          builder: (dialogContext) =>
              _MovementDialog(kind: kind, vehicles: vehicles, now: now),
        );
    if (result == null || !mounted) {
      return;
    }

    setState(() => _busy = true);
    final movementResult = await _registerMovement(
      kind,
      lotVehicleId: result.vehicleId,
      occurredAt: result.occurredAt,
      notes: result.notes,
    );
    if (!mounted) {
      return;
    }
    setState(() => _busy = false);
    _reportMovementResult(kind, movementResult);
  }

  bool _hasUncheckedEquipment() {
    final items =
        ref.read(lotEquipmentItemsProvider(widget.lotId)).value ?? const [];
    return items.any((item) => !item.isFullyChecked);
  }

  Future<LotMovementOperationResult> _registerMovement(
    LotMovementKind kind, {
    String? lotVehicleId,
    DateTime? occurredAt,
    String? notes,
  }) {
    final notifier = ref.read(lotMovementsProvider(widget.lotId).notifier);
    final responsible = _responsibleId();
    return switch (kind) {
      LotMovementKind.departure => notifier.registerDeparture(
        lotVehicleId: lotVehicleId,
        occurredAt: occurredAt,
        responsibleTeamMemberId: responsible,
        notes: notes,
      ),
      LotMovementKind.arrival => notifier.registerArrival(
        lotVehicleId: lotVehicleId,
        occurredAt: occurredAt,
        responsibleTeamMemberId: responsible,
        notes: notes,
      ),
      LotMovementKind.returning => notifier.registerReturn(
        lotVehicleId: lotVehicleId,
        occurredAt: occurredAt,
        responsibleTeamMemberId: responsible,
        notes: notes,
      ),
    };
  }

  String? _responsibleId() {
    return ref
        .read(operationalLotDetailProvider(widget.lotId))
        .value
        ?.responsibleTeamMemberId;
  }

  void _reportMovementResult(
    LotMovementKind kind,
    LotMovementOperationResult result,
  ) {
    if (result.isSuccess) {
      AppSnackbar.success('${kind.label} registrada com sucesso.');
      return;
    }
    final message = result.errors.isNotEmpty
        ? result.errors.first
        : (result.message ?? 'Não foi possível registrar o movimento.');
    AppSnackbar.error(message);
  }

  @override
  Widget build(BuildContext context) {
    final lot = ref.watch(operationalLotDetailProvider(widget.lotId)).value;
    if (lot == null) {
      return const SizedBox.shrink();
    }

    final actions = _actionsFor(lot);
    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        alignment: WrapAlignment.end,
        children: [
          for (final action in actions)
            action.build(
              context,
              _busy,
              onTap: switch (action.kind) {
                _ActionKind.transition => () => _transition(action.target!),
                _ActionKind.cancel => _cancel,
                _ActionKind.movement => () => _openMovementDialog(
                  action.movementKind!,
                ),
              },
            ),
        ],
      ),
    );
  }

  List<_LotAction> _actionsFor(OperationalLot lot) {
    switch (lot.status) {
      case OperationalLotStatus.planned:
        return [
          _LotAction.transition(
            label: 'Iniciar preparação',
            target: OperationalLotStatus.preparing,
          ),
          _LotAction.cancel(label: 'Cancelar lote'),
        ];
      case OperationalLotStatus.preparing:
        return [
          _LotAction.transition(
            label: 'Marcar como pronto',
            target: OperationalLotStatus.ready,
          ),
          _LotAction.cancel(label: 'Cancelar lote'),
        ];
      case OperationalLotStatus.ready:
        return [
          _LotAction.transition(
            label: 'Iniciar operação',
            target: OperationalLotStatus.inOperation,
          ),
          _LotAction.movement(
            label: 'Registrar saída',
            kind: LotMovementKind.departure,
          ),
        ];
      case OperationalLotStatus.inOperation:
        return [
          _LotAction.transition(
            label: 'Iniciar retorno',
            target: OperationalLotStatus.returning,
          ),
          _LotAction.movement(
            label: 'Registrar chegada',
            kind: LotMovementKind.arrival,
          ),
          _LotAction.movement(
            label: 'Registrar retorno',
            kind: LotMovementKind.returning,
          ),
        ];
      case OperationalLotStatus.returning:
        return [
          _LotAction.transition(
            label: 'Iniciar conferência',
            target: OperationalLotStatus.review,
          ),
        ];
      case OperationalLotStatus.review:
        return [
          _LotAction.transition(
            label: 'Finalizar lote',
            target: OperationalLotStatus.finalized,
          ),
        ];
      case OperationalLotStatus.finalized:
      case OperationalLotStatus.cancelled:
        return const [];
    }
  }
}

/// Dialog used to register a movement (departure/arrival/return) with
/// vehicle selection (when the lot has vehicles), date/time (never future)
/// and an optional observation. No business rule lives here — the service
/// validates everything on submit.
class _MovementDialog extends StatefulWidget {
  const _MovementDialog({
    required this.kind,
    required this.vehicles,
    required this.now,
  });

  final LotMovementKind kind;
  final List<LotVehicle> vehicles;
  final DateTime now;

  @override
  State<_MovementDialog> createState() => _MovementDialogState();
}

class _MovementDialogState extends State<_MovementDialog> {
  late String? _vehicleId;
  DateTime? _date;
  late final TextEditingController _timeController;
  late final TextEditingController _notesController;
  String? _timeError;

  @override
  void initState() {
    super.initState();
    _vehicleId = widget.vehicles.isNotEmpty ? widget.vehicles.first.id : null;
    _date = widget.now;
    final hour = widget.now.hour.toString().padLeft(2, '0');
    final minute = widget.now.minute.toString().padLeft(2, '0');
    _timeController = TextEditingController(text: '$hour:$minute');
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _timeController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  String get _title => switch (widget.kind) {
    LotMovementKind.departure => 'Registrar saída',
    LotMovementKind.arrival => 'Registrar chegada',
    LotMovementKind.returning => 'Registrar retorno',
  };

  (int, int)? _parseTime(String text) {
    final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(text);
    if (match == null) {
      return null;
    }
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null || hour > 23 || minute > 59) {
      return null;
    }
    return (hour, minute);
  }

  void _submit() {
    DateTime? occurredAt;
    if (_date != null) {
      final time = _parseTime(_timeController.text.trim());
      if (time == null) {
        setState(() {
          _timeError = 'Hora inválida. Use o formato HH:mm.';
        });
        return;
      }
      occurredAt = DateTime(
        _date!.year,
        _date!.month,
        _date!.day,
        time.$1,
        time.$2,
      );
    }
    Navigator.of(context).pop((
      vehicleId: _vehicleId,
      occurredAt: occurredAt,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(_title, style: AppTextStyles.titleMedium),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              key: const Key('operational_lot_movement_vehicle'),
              initialValue: _vehicleId,
              decoration: const InputDecoration(labelText: 'Veículo'),
              items: [
                for (final vehicle in widget.vehicles)
                  DropdownMenuItem(
                    value: vehicle.id,
                    child: Text(vehicle.plate),
                  ),
              ],
              onChanged: (value) => setState(() => _vehicleId = value),
            ),
            const SizedBox(height: 12),
            AppDateField(
              fieldKey: const Key('operational_lot_movement_date'),
              label: 'Data',
              value: _date,
              onChanged: (value) => setState(() => _date = value),
              firstDate: DateTime(now.year - 2),
              lastDate: now,
              optional: true,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('operational_lot_movement_time'),
              controller: _timeController,
              decoration: InputDecoration(
                labelText: 'Hora',
                hintText: 'HH:mm',
                errorText: _timeError,
              ),
              keyboardType: TextInputType.number,
              inputFormatters: [
                DigitMaskFormatter(mask: '##:##', maxDigits: 4),
              ],
              onChanged: (_) {
                if (_timeError != null) {
                  setState(() => _timeError = null);
                }
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('operational_lot_movement_notes'),
              controller: _notesController,
              decoration: const InputDecoration(labelText: 'Observações'),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          key: const Key('operational_lot_movement_confirm'),
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.background,
          ),
          child: const Text('Confirmar'),
        ),
      ],
    );
  }
}

enum _ActionKind { transition, cancel, movement }

class _LotAction {
  const _LotAction._({
    required this.label,
    required this.kind,
    this.target,
    this.movementKind,
    this.isDanger = false,
  });

  factory _LotAction.transition({
    required String label,
    required OperationalLotStatus target,
  }) {
    return _LotAction._(
      label: label,
      kind: _ActionKind.transition,
      target: target,
    );
  }

  factory _LotAction.cancel({required String label}) {
    return _LotAction._(label: label, kind: _ActionKind.cancel, isDanger: true);
  }

  factory _LotAction.movement({
    required String label,
    required LotMovementKind kind,
  }) {
    return _LotAction._(
      label: label,
      kind: _ActionKind.movement,
      movementKind: kind,
    );
  }

  final String label;
  final _ActionKind kind;
  final OperationalLotStatus? target;
  final LotMovementKind? movementKind;
  final bool isDanger;

  Widget build(BuildContext context, bool busy, {required VoidCallback onTap}) {
    if (isDanger) {
      return OutlinedButton(
        onPressed: busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
        child: Text(label),
      );
    }
    if (kind == _ActionKind.movement) {
      return OutlinedButton(
        onPressed: busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
        child: Text(label),
      );
    }
    return FilledButton(
      onPressed: busy ? null : onTap,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.background,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
      child: Text(label),
    );
  }
}
