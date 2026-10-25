import 'package:eventpro/features/contracts/pdf/services/contract_pdf_export_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/lot_checklist_item_repository_provider.dart';
import '../../providers/lot_equipment_item_repository_provider.dart';
import '../../providers/lot_movement_repository_provider.dart';
import '../../providers/lot_team_member_repository_provider.dart';
import '../../providers/lot_vehicle_repository_provider.dart';
import '../../providers/operational_lot_repository_provider.dart';
import '../services/operational_checklist_pdf_generator_service.dart';

/// Serviço de geração do PDF operacional do checklist, composto a partir dos
/// repositórios reais do módulo de Operations (mesmo padrão do PDF de
/// contrato: Service → Repository, sem acesso direto ao Drift).
final operationalChecklistPdfGeneratorServiceProvider =
    Provider<OperationalChecklistPdfGeneratorService>((ref) {
      return OperationalChecklistPdfGeneratorService(
        lotRepository: ref.watch(operationalLotRepositoryProvider),
        equipmentItemRepository: ref.watch(lotEquipmentItemRepositoryProvider),
        checklistItemRepository: ref.watch(lotChecklistItemRepositoryProvider),
        teamMemberRepository: ref.watch(lotTeamMemberRepositoryProvider),
        vehicleRepository: ref.watch(lotVehicleRepositoryProvider),
        movementRepository: ref.watch(lotMovementRepositoryProvider),
      );
    });

/// Exportação (salvar em desktop / compartilhar em mobile) reutilizando a
/// infraestrutura de PDF já existente no OPPER PRO (mesma do contrato).
final operationalChecklistPdfExportServiceProvider =
    Provider<ContractPdfExportService>((ref) {
      return const PlatformContractPdfExportService();
    });
