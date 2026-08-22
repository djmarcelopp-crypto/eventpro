import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/brazilian_date_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_section_header.dart';
import '../../../core/widgets/feedback/app_snackbar.dart';
import '../../catalog/utils/catalog_price_formatter.dart';
import '../../quotes/utils/quote_money.dart';
import '../models/lot_checklist_category.dart';
import '../models/lot_checklist_item.dart';
import '../models/lot_equipment_item.dart';
import '../models/lot_equipment_item_operation_result.dart';
import '../models/lot_movement_kind.dart';
import '../models/lot_team_member.dart';
import '../providers/lot_checklist_items_controller.dart';
import '../providers/lot_children_providers.dart';
import '../providers/lot_equipment_items_controller.dart';
import '../providers/lot_movements_provider.dart';

/// Shared premium section wrapper: [AppSectionHeader] inside an [AppCard].
class OperationalLotSectionCard extends StatelessWidget {
  const OperationalLotSectionCard({
    super.key,
    required this.title,
    this.trailing,
    required this.child,
  });

  final String title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionHeader(title: title, trailing: trailing),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _EmptySection extends StatelessWidget {
  const _EmptySection({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: AppTextStyles.caption.copyWith(
          color: AppColors.secondaryText,
        ),
      ),
    );
  }
}

/// CONFERÊNCIA DE EQUIPAMENTOS — interactive operational section.
///
/// Each line shows the planned quantity plus interactive steppers for
/// separated/checked/departed/returned quantities. Mutations go exclusively
/// through [LotEquipmentItemsNotifier] → `LotEquipmentItemService`; invalid
/// attempts (above planned, ordering rules, closed lot…) surface the service
/// message through [AppSnackbar] — no business rule is duplicated here.
class OperationalLotEquipmentSection extends ConsumerWidget {
  const OperationalLotEquipmentSection({super.key, required this.lotId});

  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipment = ref.watch(lotEquipmentItemsProvider(lotId));

    return OperationalLotSectionCard(
      key: const Key('operational_lot_section_equipment'),
      title: 'Conferência de Equipamentos',
      child: equipment.when(
        loading: () => const _EmptySection(message: 'Carregando…'),
        error: (error, _) => _EmptySection(message: 'Erro: $error'),
        data: (items) {
          if (items.isEmpty) {
            return const _EmptySection(
              message: 'Nenhum equipamento previsto.',
            );
          }
          return Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: AppColors.border),
                _EquipmentRow(lotId: lotId, item: items[i]),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _EquipmentRow extends ConsumerWidget {
  const _EquipmentRow({required this.lotId, required this.item});

  final String lotId;
  final LotEquipmentItem item;

  Future<void> _record(
    BuildContext context,
    WidgetRef ref,
    Future<LotEquipmentItemOperationResult> Function() operation,
  ) async {
    final result = await operation();
    if (!result.isSuccess && context.mounted) {
      final message = result.message ??
          (result.errors.isNotEmpty
              ? result.errors.first
              : 'Não foi possível atualizar a quantidade.');
      AppSnackbar.error(message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(lotEquipmentItemsProvider(lotId).notifier);
    final planned = item.plannedQuantity;
    final separated = item.separatedQuantity;
    final checked = item.checkedQuantity;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AppIcon(
                AppIconGlyph.box,
                size: 16,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.equipmentName,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 12),
              _ConferenceStatusChip(item: item),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _QuantityLabel(
                key: const Key('equipment_qty_label'),
                label: 'PLANEJADO',
                value: planned,
                color: AppColors.secondaryText,
              ),
              _QuantityStepper(
                key: Key('equipment_separation_${item.id}'),
                label: 'SEPARADO',
                value: separated,
                color: AppColors.warning,
                onMinus: () => _record(
                  context,
                  ref,
                  () => notifier.recordSeparation(
                    itemId: item.id,
                    quantity: separated - 1,
                  ),
                ),
                onPlus: () => _record(
                  context,
                  ref,
                  () => notifier.recordSeparation(
                    itemId: item.id,
                    quantity: separated + 1,
                  ),
                ),
              ),
              _QuantityStepper(
                key: Key('equipment_check_${item.id}'),
                label: 'CONFERIDO',
                value: checked,
                color: AppColors.success,
                onMinus: () => _record(
                  context,
                  ref,
                  () => notifier.recordCheck(
                    itemId: item.id,
                    quantity: checked - 1,
                  ),
                ),
                onPlus: () => _record(
                  context,
                  ref,
                  () => notifier.recordCheck(
                    itemId: item.id,
                    quantity: checked + 1,
                  ),
                ),
              ),
              _QuantityStepper(
                key: Key('equipment_departure_${item.id}'),
                label: 'SAÍDA',
                value: item.departureQuantity,
                color: AppColors.primary,
                onMinus: () => _record(
                  context,
                  ref,
                  () => notifier.recordDeparture(
                    itemId: item.id,
                    quantity: item.departureQuantity - 1,
                  ),
                ),
                onPlus: () => _record(
                  context,
                  ref,
                  () => notifier.recordDeparture(
                    itemId: item.id,
                    quantity: item.departureQuantity + 1,
                  ),
                ),
              ),
              _QuantityStepper(
                key: Key('equipment_return_${item.id}'),
                label: 'RETORNO',
                value: item.returnQuantity,
                color: AppColors.success,
                onMinus: () => _record(
                  context,
                  ref,
                  () => notifier.recordReturn(
                    itemId: item.id,
                    quantity: item.returnQuantity - 1,
                  ),
                ),
                onPlus: () => _record(
                  context,
                  ref,
                  () => notifier.recordReturn(
                    itemId: item.id,
                    quantity: item.returnQuantity + 1,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Discrete visual conference indicator: ✓ conferido / ⚠ pendente /
/// ✕ divergência (glyph equivalents from the design system).
class _ConferenceStatusChip extends StatelessWidget {
  const _ConferenceStatusChip({required this.item});

  final LotEquipmentItem item;

  @override
  Widget build(BuildContext context) {
    final (icon, label, color) = _state(item);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  (IconData, String, Color) _state(LotEquipmentItem item) {
    if (item.hasReturnDiscrepancy) {
      return (Icons.error_outline_rounded, 'DIVERGÊNCIA', AppColors.error);
    }
    if (item.isFullyChecked) {
      return (Icons.check_rounded, 'CONFERIDO', AppColors.success);
    }
    if (item.checkedQuantity > 0) {
      return (Icons.error_outline_rounded, 'PENDENTE', AppColors.warning);
    }
    return (Icons.radio_button_unchecked_rounded, 'PENDENTE', AppColors.warning);
  }
}

class _QuantityLabel extends StatelessWidget {
  const _QuantityLabel({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              fontSize: 10,
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$value',
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// [−] [value] [+] compact stepper bound to a [LotEquipmentItemService]
/// operation. The service enforces the domain rules; the UI only reacts to
/// its result (invalid attempts surface through [AppSnackbar]).
class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final int value;
  final Color color;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text(
              label,
              style: AppTextStyles.caption.copyWith(
                fontSize: 10,
                color: color,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            key: Key('${_keyTag()}_minus'),
            onTap: onMinus,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(6),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Icon(Icons.remove_rounded, size: 14, color: color),
            ),
          ),
          Container(
            width: 30,
            alignment: Alignment.center,
            child: Text(
              '$value',
              style: AppTextStyles.titleSmall.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.white,
              ),
            ),
          ),
          InkWell(
            key: Key('${_keyTag()}_plus'),
            onTap: onPlus,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(6),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
              child: Icon(Icons.add_rounded, size: 14, color: color),
            ),
          ),
        ],
      ),
    );
  }

  String _keyTag() {
    final key = this.key;
    if (key is ValueKey<String>) {
      return key.value;
    }
    return 'quantity_stepper';
  }
}

/// EQUIPE — snapshot data only (name/role/daily rate/rating/responsible).
class OperationalLotTeamSection extends ConsumerWidget {
  const OperationalLotTeamSection({super.key, required this.lotId});

  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(lotTeamMembersProvider(lotId));

    return OperationalLotSectionCard(
      key: const Key('operational_lot_section_team'),
      title: 'Equipe',
      child: team.when(
        loading: () => const _EmptySection(message: 'Carregando…'),
        error: (error, _) => _EmptySection(message: 'Erro: $error'),
        data: (members) {
          if (members.isEmpty) {
            return const _EmptySection(message: 'Nenhum colaborador previsto.');
          }
          return Column(
            children: [
              for (var i = 0; i < members.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: AppColors.border),
                _TeamRow(member: members[i]),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({required this.member});

  final LotTeamMember member;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          const AppIcon(AppIconGlyph.team, size: 16, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  member.name,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  member.roleName,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.secondaryText,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            CatalogPriceFormatter.format(
              QuoteMoney.centsToReais(member.dailyRate),
            ),
            style: AppTextStyles.caption.copyWith(
              color: AppColors.mutedWhite,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (member.professionalRating != null) ...[
            const SizedBox(width: 8),
            Text(
              '⭐ ${member.professionalRating}',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (member.isResponsible) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.4),
                ),
              ),
              child: Text(
                'RESPONSÁVEL',
                style: AppTextStyles.caption.copyWith(
                  fontSize: 10,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// VEÍCULOS — plate, driver (from the lot team snapshot), planned window.
class OperationalLotVehiclesSection extends ConsumerWidget {
  const OperationalLotVehiclesSection({super.key, required this.lotId});

  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehiclesAsync = ref.watch(lotVehiclesProvider(lotId));
    final teamAsync = ref.watch(lotTeamMembersProvider(lotId));
    final team = teamAsync.value ?? const <LotTeamMember>[];

    String? driverName(String? teamMemberId) {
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

    return OperationalLotSectionCard(
      key: const Key('operational_lot_section_vehicles'),
      title: 'Veículos',
      child: vehiclesAsync.when(
        loading: () => const _EmptySection(message: 'Carregando…'),
        error: (error, _) => _EmptySection(message: 'Erro: $error'),
        data: (vehicles) {
          if (vehicles.isEmpty) {
            return const _EmptySection(message: 'Nenhum veículo previsto.');
          }
          return Column(
            children: [
              for (var i = 0; i < vehicles.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const AppIcon(
                        AppIconGlyph.logistics,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vehicles[i].plate,
                              style: AppTextStyles.bodyMedium.copyWith(
                                color: AppColors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (driverName(vehicles[i].driverTeamMemberId) !=
                                null) ...[
                              const SizedBox(height: 2),
                              Text(
                                'Motorista: '
                                '${driverName(vehicles[i].driverTeamMemberId)}',
                                style: AppTextStyles.caption.copyWith(
                                  color: AppColors.secondaryText,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _PlannedWindow(
                        departure: vehicles[i].plannedDepartureAt,
                        returnAt: vehicles[i].plannedReturnAt,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PlannedWindow extends StatelessWidget {
  const _PlannedWindow({required this.departure, required this.returnAt});

  final DateTime? departure;
  final DateTime? returnAt;

  @override
  Widget build(BuildContext context) {
    final departureText = departure == null
        ? '–'
        : 'Saída ${_formatDateTime(departure!)}';
    final returnText =
        returnAt == null ? '–' : 'Retorno ${_formatDateTime(returnAt!)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          departureText,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.mutedWhite,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          returnText,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.secondaryText,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

/// CHECKLIST OPERACIONAL — interactive checklist grouped by category with the
/// □/✓ pattern and the X/Y progress. Tapping an item calls
/// `LotChecklistService.markDone()`/`markUndone()` through
/// [LotChecklistItemsNotifier]; blocked lots surface the service message.
class OperationalLotChecklistSection extends ConsumerWidget {
  const OperationalLotChecklistSection({super.key, required this.lotId});

  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checklist = ref.watch(lotChecklistItemsProvider(lotId));

    return OperationalLotSectionCard(
      key: const Key('operational_lot_section_checklist'),
      title: 'Checklist Operacional',
      child: checklist.when(
        loading: () => const _EmptySection(message: 'Carregando…'),
        error: (error, _) => _EmptySection(message: 'Erro: $error'),
        data: (items) {
          if (items.isEmpty) {
            return const _EmptySection(
              message: 'Nenhum item de checklist.',
            );
          }
          final done = items.where((item) => item.isDone).length;
          final grouped = <LotChecklistCategory, List<LotChecklistItem>>{};
          for (final item in items) {
            grouped.putIfAbsent(item.category, () => []).add(item);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '$done/${items.length} concluídos',
                  key: const Key('operational_lot_checklist_progress'),
                  style: AppTextStyles.titleSmall.copyWith(
                    fontSize: 12,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: items.isEmpty ? 0 : done / items.length,
                  minHeight: 4,
                  backgroundColor: AppColors.surfaceVariant,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 8),
              for (final category in LotChecklistCategory.values)
                if (grouped[category] case final categoryItems?) ...[
                  const SizedBox(height: 10),
                  Text(
                    category.label.toUpperCase(),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.white.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final item in categoryItems)
                    _ChecklistItemRow(lotId: lotId, item: item),
                ],
            ],
          );
        },
      ),
    );
  }
}

class _ChecklistItemRow extends ConsumerWidget {
  const _ChecklistItemRow({required this.lotId, required this.item});

  final String lotId;
  final LotChecklistItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDone = item.isDone;
    final color = isDone ? AppColors.success : AppColors.secondaryText;

    return InkWell(
      key: Key('checklist_item_${item.id}'),
      onTap: () async {
        final notifier = ref.read(lotChecklistItemsProvider(lotId).notifier);
        final result = isDone
            ? await notifier.markUndone(itemId: item.id)
            : await notifier.markDone(itemId: item.id);
        if (!result.isSuccess && context.mounted) {
          final message = result.message ??
              (result.errors.isNotEmpty
                  ? result.errors.first
                  : 'Não foi possível atualizar o checklist.');
          AppSnackbar.error(message);
        }
      },
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isDone ? '✓' : '□',
              style: AppTextStyles.bodyMedium.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                item.title,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: isDone
                      ? AppColors.white.withValues(alpha: 0.7)
                      : AppColors.mutedWhite,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                  decorationColor: AppColors.white.withValues(alpha: 0.4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// MOVIMENTAÇÃO — SAÍDA/CHEGADA/RETORNO events with date/time, vehicle and
/// responsible (resolved from the lot snapshot when available).
class OperationalLotMovementsSection extends ConsumerWidget {
  const OperationalLotMovementsSection({super.key, required this.lotId});

  final String lotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final movementsAsync = ref.watch(lotMovementsProvider(lotId));
    final vehicles = ref.watch(lotVehiclesProvider(lotId)).value ?? const [];
    final team = ref.watch(lotTeamMembersProvider(lotId)).value ?? const [];

    String? plateFor(String? lotVehicleId) {
      if (lotVehicleId == null) {
        return null;
      }
      for (final vehicle in vehicles) {
        if (vehicle.id == lotVehicleId) {
          return vehicle.plate;
        }
      }
      return null;
    }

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

    return OperationalLotSectionCard(
      key: const Key('operational_lot_section_movements'),
      title: 'Movimentação',
      child: movementsAsync.when(
        loading: () => const _EmptySection(message: 'Carregando…'),
        error: (error, _) => _EmptySection(message: 'Erro: $error'),
        data: (movements) {
          if (movements.isEmpty) {
            return const _EmptySection(message: 'Nenhum movimento registrado.');
          }
          return Column(
            children: [
              for (var i = 0; i < movements.length; i++) ...[
                if (i > 0)
                  const Divider(height: 1, color: AppColors.border),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _kindColor(movements[i].kind)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Icon(
                          _kindIcon(movements[i].kind),
                          size: 15,
                          color: _kindColor(movements[i].kind),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              movements[i].kind.label.toUpperCase(),
                              style: AppTextStyles.titleSmall.copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _kindColor(movements[i].kind),
                                letterSpacing: 0.8,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _formatDateTime(movements[i].occurredAt),
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          if (plateFor(movements[i].lotVehicleId) != null)
                            Text(
                              plateFor(movements[i].lotVehicleId)!,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.mutedWhite,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (responsibleName(
                                movements[i].responsibleTeamMemberId,
                              ) !=
                              null) ...[
                            const SizedBox(height: 2),
                            Text(
                              responsibleName(
                                movements[i].responsibleTeamMemberId,
                              )!,
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

Color _kindColor(LotMovementKind kind) {
  return switch (kind) {
    LotMovementKind.departure => AppColors.primary,
    LotMovementKind.arrival => AppColors.warning,
    LotMovementKind.returning => AppColors.success,
  };
}

IconData _kindIcon(LotMovementKind kind) {
  return switch (kind) {
    LotMovementKind.departure => Icons.arrow_upward_rounded,
    LotMovementKind.arrival => Icons.arrow_downward_rounded,
    LotMovementKind.returning => Icons.undo_rounded,
  };
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  final date = BrazilianDateFormat.format(local);
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$date às $hour:$minute';
}
