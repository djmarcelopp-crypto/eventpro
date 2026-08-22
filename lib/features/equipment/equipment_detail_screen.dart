import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import 'equipment_feedback.dart';
import 'models/equipment.dart';
import 'models/equipment_delete_result.dart';
import 'models/equipment_status.dart';
import 'providers/equipment_availability_provider.dart';
import 'providers/equipment_category_provider.dart';
import 'providers/equipment_image_services_provider.dart';
import 'providers/equipment_provider.dart';
import 'utils/equipment_deletion_coordinator.dart';
import 'widgets/equipment_image_view.dart';
import 'widgets/equipment_section_header.dart';

/// Premium "ficha técnica" do equipamento (master detail).
///
/// Reproduz a referência visual aprovada (Estoque & Equipamentos): hero com
/// foto/placeholder, nome em destaque, badge de status, chips de quantidade,
/// e corpo em duas colunas (INFORMAÇÕES + DISPONIBILIDADE) aproveitando a
/// largura da tela. Todas as funcionalidades existentes são preservadas.
class EquipmentDetailScreen extends ConsumerWidget {
  const EquipmentDetailScreen({super.key, required this.equipmentId});

  final String equipmentId;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Excluir equipamento'),
          content: const Text(
            'Esta ação remove o equipamento do inventário e a foto associada. '
            'Continuar?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              key: const Key('equipment_delete_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );
    if (confirmed != true) {
      return;
    }

    final result = await EquipmentDeletionCoordinator.deletePermanently(
      equipmentId: equipmentId,
      notifier: ref.read(equipmentProvider.notifier),
      imageStorage: ref.read(equipmentImageStorageProvider),
    );

    if (!context.mounted) {
      return;
    }

    if (!result.isRemoved) {
      EquipmentFeedbackPresenter.showError(
        EquipmentFeedbackPresenter.equipmentDeleteError(result),
      );
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) {
        return;
      }
      context.go(AppRoutes.equipment);
      if (result.status ==
          EquipmentDeleteStatus.deletedWithImageCleanupWarning) {
        EquipmentFeedbackPresenter.showError(
          EquipmentFeedbackPresenter.equipmentDeleteError(result),
        );
      } else {
        EquipmentFeedbackPresenter.showSnackBar(
          EquipmentFeedback.equipmentDeleted,
        );
      }
    });
  }

  Future<void> _addPhoto(
    BuildContext context,
    WidgetRef ref,
    Equipment equipment,
  ) async {
    final picker = ref.read(equipmentImagePickerProvider);
    final pickResult = await picker.pickImage();
    if (pickResult == null || !context.mounted) {
      return;
    }

    final storage = ref.read(equipmentImageStorageProvider);
    final stagedReference = await storage.stageFromPick(
      bytes: pickResult.bytes,
      extension: pickResult.extension,
    );

    final committedReference = await storage.commitStaged(
      stagedReference: stagedReference,
      ownerId: equipment.id,
    );

    final updated = equipment.copyWith(imageReference: committedReference);
    final result = await ref
        .read(equipmentProvider.notifier)
        .updateEquipment(updated);

    if (!result.isSuccess && context.mounted) {
      await storage.deleteCommitted(committedReference);
      EquipmentFeedbackPresenter.showError(
        EquipmentFeedbackPresenter.equipmentWriteError(result),
      );
      return;
    }

    if (context.mounted) {
      EquipmentFeedbackPresenter.showSnackBar(
        EquipmentFeedback.equipmentUpdated,
      );
    }
  }

  Color _statusColor(EquipmentStatus status) => switch (status) {
        EquipmentStatus.available => AppColors.success,
        EquipmentStatus.reserved => AppColors.primary,
        EquipmentStatus.maintenance => AppColors.warning,
        EquipmentStatus.inactive => AppColors.secondaryText,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final equipmentAsync = ref.watch(equipmentProvider);
    final categories =
        ref.watch(equipmentCategoryProvider).value ?? const [];
    final availabilityAsync = ref.watch(equipmentAvailabilityProvider);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        automaticallyImplyLeading: false,
        titleSpacing: 24,
        leading: IconButton(
          key: const Key('equipment_detail_back_button'),
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () => context.pop(),
        ),
        title: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ESTOQUE',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'DETALHE DO EQUIPAMENTO',
              style: AppTextStyles.titleSmall.copyWith(
                color: AppColors.white,
                fontSize: 16,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('equipment_edit_button'),
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Editar',
            onPressed: () =>
                context.push(AppRoutes.equipmentEdit(equipmentId)),
          ),
          IconButton(
            key: const Key('equipment_delete_button'),
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Excluir',
            onPressed: () => _delete(context, ref),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 24),
            child: Center(
              child: Text(
                'EVENTPRO',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            height: 1,
            color: AppColors.border,
          ),
        ),
      ),
      body: equipmentAsync.when(
        data: (items) {
          final equipment = items
              .where((item) => item.id == equipmentId)
              .firstOrNull;
          if (equipment == null) {
            return Center(
              child: Text(
                'Equipamento não encontrado.',
                style: AppTextStyles.bodyMedium,
              ),
            );
          }
          final categoryName = categories
                  .where((category) => category.id == equipment.categoryId)
                  .map((category) => category.name)
                  .firstOrNull ??
              '—';

          final availability = availabilityAsync.value
              ?.where((a) => a.equipmentId == equipment.id)
              .firstOrNull;

          return _EquipmentDetailBody(
            equipment: equipment,
            categoryName: categoryName,
            availabilityAvailableQuantity:
                availability?.availableQuantity,
            availabilityReservedQuantity: availability?.reservedQuantity,
            statusColor: _statusColor(equipment.status),
            onAddPhoto: () => _addPhoto(context, ref, equipment),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(
          child: Text(
            'Não foi possível carregar o equipamento.',
            style: AppTextStyles.bodyMedium,
          ),
        ),
      ),
    );
  }
}

/// Corpo do detalhe premium: hero + colunas de informações e disponibilidade.
class _EquipmentDetailBody extends StatelessWidget {
  const _EquipmentDetailBody({
    required this.equipment,
    required this.categoryName,
    required this.statusColor,
    required this.onAddPhoto,
    this.availabilityAvailableQuantity,
    this.availabilityReservedQuantity,
  });

  final Equipment equipment;
  final String categoryName;
  final Color statusColor;
  final VoidCallback onAddPhoto;
  final int? availabilityAvailableQuantity;
  final int? availabilityReservedQuantity;

  @override
  Widget build(BuildContext context) {
    final description = equipment.description.trim();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Hero do equipamento.
                  EquipmentImageView(
                    imageReference: equipment.imageReference,
                    width: width > 720 ? 520 : null,
                    height: 280,
                    borderRadius: 16,
                    showAddPhotoAction: equipment.imageReference == null,
                    onAddPhoto: onAddPhoto,
                  ),
                  const SizedBox(height: 32),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              equipment.name.toUpperCase(),
                              style: AppTextStyles.displayLarge.copyWith(
                                fontSize: 34,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              categoryName,
                              style: AppTextStyles.bodyLarge.copyWith(
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      _StatusBadge(
                        label: equipment.status.label,
                        color: statusColor,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _QuantityChips(
                    totalQuantity: equipment.totalQuantity,
                    availableQuantity: availabilityAvailableQuantity,
                  ),
                  const SizedBox(height: 36),
                  // Colunas de informações + disponibilidade.
                  LayoutBuilder(
                    builder: (context, inner) {
                      final info = _InformationsColumn(
                        equipment: equipment,
                        categoryName: categoryName,
                        description: description,
                        onEdit: () => context.push(
                          AppRoutes.equipmentEdit(equipment.id),
                        ),
                      );
                      final availability = _AvailabilityColumn(
                        totalQuantity: equipment.totalQuantity,
                        availableQuantity: availabilityAvailableQuantity,
                        reservedQuantity: availabilityReservedQuantity,
                      );

                      if (inner.maxWidth >= 720) {
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 6, child: info),
                            const SizedBox(width: 40),
                            Expanded(flex: 4, child: availability),
                          ],
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          info,
                          const SizedBox(height: 36),
                          availability,
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: 0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuantityChips extends StatelessWidget {
  const _QuantityChips({
    required this.totalQuantity,
    this.availableQuantity,
  });

  final int totalQuantity;
  final int? availableQuantity;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: [
        _QuantityChip(
          key: const Key('equipment_detail_total_qty'),
          label: 'Total',
          value: '$totalQuantity',
          color: AppColors.primary,
        ),
        if (availableQuantity != null)
          _QuantityChip(
            key: const Key('equipment_detail_available_qty'),
            label: 'Disponível',
            value: '$availableQuantity',
            color: AppColors.success,
          ),
      ],
    );
  }
}

class _QuantityChip extends StatelessWidget {
  const _QuantityChip({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label.toUpperCase(),
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            value,
            style: AppTextStyles.headlineMedium.copyWith(
              fontSize: 20,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _InformationsColumn extends StatelessWidget {
  const _InformationsColumn({
    required this.equipment,
    required this.categoryName,
    required this.description,
    required this.onEdit,
  });

  final Equipment equipment;
  final String categoryName;
  final String description;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EquipmentSectionHeader(title: 'Informações'),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (description.isNotEmpty) ...[
                _InfoRow(label: 'Descrição', value: description),
                const SizedBox(height: 18),
              ],
              _InfoRow(label: 'Categoria', value: categoryName),
              const SizedBox(height: 18),
              if (equipment.serialNumber != null &&
                  equipment.serialNumber!.isNotEmpty) ...[
                _InfoRow(
                  label: 'Número de série',
                  value: equipment.serialNumber!,
                ),
                const SizedBox(height: 18),
              ],
              if (equipment.barcode != null && equipment.barcode!.isNotEmpty) ...[
                _InfoRow(label: 'Código de barras', value: equipment.barcode!),
                const SizedBox(height: 18),
              ],
              _InfoRow(label: 'Quantidade total', value: '${equipment.totalQuantity}'),
              const SizedBox(height: 18),
              _InfoRow(label: 'Status', value: equipment.status.label),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton.icon(
          key: const Key('equipment_detail_edit_button'),
          onPressed: onEdit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.background,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Editar equipamento'),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 150,
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.white.withValues(alpha: 0.6),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _AvailabilityColumn extends StatelessWidget {
  const _AvailabilityColumn({
    required this.totalQuantity,
    this.availableQuantity,
    this.reservedQuantity,
  });

  final int totalQuantity;
  final int? availableQuantity;
  final int? reservedQuantity;

  @override
  Widget build(BuildContext context) {
    final available = availableQuantity;
    final reserved = reservedQuantity;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const EquipmentSectionHeader(title: 'Disponibilidade'),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _AvailabilityLine(
                label: 'Total em estoque',
                value: '$totalQuantity',
                color: AppColors.primary,
              ),
              if (reserved != null) ...[
                const SizedBox(height: 14),
                _AvailabilityLine(
                  label: 'Reservado',
                  value: '$reserved',
                  color: AppColors.warning,
                ),
              ],
              if (available != null) ...[
                const SizedBox(height: 14),
                _AvailabilityLine(
                  label: 'Disponível agora',
                  value: '$available',
                  color: AppColors.success,
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    key: const Key('equipment_detail_availability_bar'),
                    value: totalQuantity == 0
                        ? 0
                        : (available / totalQuantity).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppColors.border,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppColors.success,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AvailabilityLine extends StatelessWidget {
  const _AvailabilityLine({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.white.withValues(alpha: 0.7),
            ),
          ),
        ),
        Text(
          value,
          style: AppTextStyles.titleMedium.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
