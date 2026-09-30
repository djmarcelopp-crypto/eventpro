import 'package:eventpro/features/equipment/data/repositories/equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/quote_equipment_repository.dart';
import 'package:eventpro/features/logistics/data/repositories/quote_vehicle_repository.dart';
import 'package:eventpro/features/logistics/data/repositories/vehicle_repository.dart';
import 'package:eventpro/features/operations/data/repositories/lot_status_history_repository.dart';
import 'package:eventpro/features/operations/data/repositories/operational_lot_repository.dart';
import 'package:eventpro/features/operations/models/lot_equipment_item.dart';
import 'package:eventpro/features/operations/models/lot_team_member.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';
import 'package:eventpro/features/operations/models/lot_vehicle.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_creation_result.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:eventpro/features/operations/models/operational_lot_transition_result.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_generator.dart';
import 'package:eventpro/features/operations/utils/lot_checklist_item_validator.dart';
import 'package:eventpro/features/operations/utils/lot_equipment_item_validator.dart';
import 'package:eventpro/features/operations/utils/lot_team_member_validator.dart';
import 'package:eventpro/features/operations/utils/lot_vehicle_validator.dart';
import 'package:eventpro/features/operations/utils/operational_lot_status_transitions.dart';
import 'package:eventpro/features/operations/utils/operational_lot_validator.dart';
import 'package:eventpro/features/quotes/data/repositories/quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/team/data/repositories/quote_team_repository.dart';
import 'package:eventpro/features/team/data/repositories/team_member_repository.dart';
import 'package:eventpro/features/team/data/repositories/team_role_repository.dart';
import 'package:uuid/uuid.dart';

/// Coordinates the operational lot lifecycle: creation from an approved
/// quote, status transitions and cancellation.
///
/// **Eligibility:** only `QuoteStatus.approved` quotes generate a lot. This
/// rule lives exclusively here (never duplicated in DAOs/repositories).
///
/// **Numbering:** the definitive `LOT-YYYY-NNNN` is assigned atomically by the
/// persistence layer inside the creation transaction — the number passed in
/// the [OperationalLot] is only a placeholder (see
/// [OperationalLotRepository.createLot]).
///
/// **Status:** [OperationalLotStatusTransitions] is the single transition
/// matrix; services never redefine it.
///
/// **Event date:** lots may be created for past events (PO rule) — the lot
/// validation deliberately omits `eventDate`, keeping the other Phase 3A
/// validations active.
///
/// No UI, providers, stock reservation or financial integration.
class OperationalLotService {
  OperationalLotService({
    required OperationalLotRepository lotRepository,
    required QuoteRepository quoteRepository,
    required QuoteEquipmentRepository quoteEquipmentRepository,
    required EquipmentRepository equipmentRepository,
    required QuoteTeamRepository quoteTeamRepository,
    required TeamMemberRepository teamMemberRepository,
    required TeamRoleRepository teamRoleRepository,
    required QuoteVehicleRepository quoteVehicleRepository,
    required VehicleRepository vehicleRepository,
    DateTime Function()? clock,
    LotStatusHistoryRepository? historyRepository,
  }) : _lotRepository = lotRepository,
       _quoteRepository = quoteRepository,
       _quoteEquipmentRepository = quoteEquipmentRepository,
       _equipmentRepository = equipmentRepository,
       _quoteTeamRepository = quoteTeamRepository,
       _teamMemberRepository = teamMemberRepository,
       _teamRoleRepository = teamRoleRepository,
       _quoteVehicleRepository = quoteVehicleRepository,
       _vehicleRepository = vehicleRepository,
       _clock = clock ?? DateTime.now,
       _historyRepository = historyRepository;

  static const _uuid = Uuid();

  static const quoteNotApprovedError =
      'Somente orçamentos aprovados podem gerar lote operacional';
  static const responsibleNotFoundError =
      'Responsável pela operação não encontrado';
  static const quoteEquipmentMissingError =
      'Equipamento do orçamento não encontrado no cadastro';
  static const quoteTeamMemberMissingError =
      'Colaborador do orçamento não encontrado no cadastro';
  static const quoteTeamRoleMissingError =
      'Função do orçamento não encontrada no cadastro';
  static const quoteVehicleMissingError =
      'Veículo do orçamento não encontrado no cadastro';

  final OperationalLotRepository _lotRepository;
  final QuoteRepository _quoteRepository;
  final QuoteEquipmentRepository _quoteEquipmentRepository;
  final EquipmentRepository _equipmentRepository;
  final QuoteTeamRepository _quoteTeamRepository;
  final TeamMemberRepository _teamMemberRepository;
  final TeamRoleRepository _teamRoleRepository;
  final QuoteVehicleRepository _quoteVehicleRepository;
  final VehicleRepository _vehicleRepository;
  final DateTime Function() _clock;

  /// Optional status-history repository (FASE 3F). When provided, every
  /// successful [transition] records a `lot_status_history` entry — the audit
  /// trail answering "o que aconteceu com este lote e quando?". Optional so
  /// pre-3F callers/tests keep working unchanged; the composition provider
  /// always injects the real repository.
  final LotStatusHistoryRepository? _historyRepository;

  /// Creates an [OperationalLot] from an approved quote, snapshotting the
  /// equipment/team/vehicles and generating the hybrid checklist. The whole
  /// graph is persisted in a single transaction (rollback on failure) and
  /// always starts in [OperationalLotStatus.planned].
  Future<OperationalLotCreationResult> createFromQuote({
    required String quoteId,
    String? responsibleTeamMemberId,
    String? notes,
    DateTime? now,
  }) async {
    final timestamp = now ?? _clock();

    final quote = await _quoteRepository.findById(quoteId);
    if (quote == null) {
      return OperationalLotCreationResult.quoteNotFound();
    }
    if (quote.status != QuoteStatus.approved) {
      return OperationalLotCreationResult.validationFailed([
        quoteNotApprovedError,
      ]);
    }

    final existingLots = await _lotRepository.listByQuoteId(quoteId);
    if (existingLots.any((lot) => !lot.isLocked)) {
      return OperationalLotCreationResult.duplicateActiveLot();
    }

    final lotId = _uuid.v7();
    final year = quote.eventSnapshot.date?.year ?? timestamp.year;
    final errors = <String>[];

    final equipmentItems = await _buildEquipmentItems(
      quoteId: quoteId,
      lotId: lotId,
      at: timestamp,
      errors: errors,
    );
    final teamMembers = await _buildTeamMembers(
      quoteId: quoteId,
      lotId: lotId,
      responsibleTeamMemberId: responsibleTeamMemberId,
      at: timestamp,
      errors: errors,
    );
    final vehicles = await _buildVehicles(
      quoteId: quoteId,
      lotId: lotId,
      at: timestamp,
      errors: errors,
    );

    var hasActiveResponsible = true;
    if (responsibleTeamMemberId != null &&
        responsibleTeamMemberId.trim().isNotEmpty) {
      final responsible = await _teamMemberRepository.findById(
        responsibleTeamMemberId,
      );
      if (responsible == null) {
        errors.add(responsibleNotFoundError);
        hasActiveResponsible = false;
      } else if (!responsible.isActive) {
        hasActiveResponsible = false;
      }
    }

    final lot = OperationalLot(
      id: lotId,
      quoteId: quoteId,
      number: _previewNumber(year),
      status: OperationalLotStatus.planned,
      eventName: quote.eventSnapshot.name,
      clientName: quote.clientSnapshot.displayName,
      eventDate: quote.eventSnapshot.date,
      // CP-2/v35 — congela a data final quando o evento é multi-dia. Persistimos
      // o `endDate` cru, não o `endCivilDate` já normalizado: assim um evento de
      // um dia continua gravando `null` e o lote segue exibindo uma data única,
      // sem coluna preenchida à toa em todo lote do sistema.
      eventEndDate: quote.eventSnapshot.endDate,
      venueName: quote.eventSnapshot.venueName,
      responsibleTeamMemberId: responsibleTeamMemberId,
      notes: notes,
      createdAt: timestamp,
      updatedAt: timestamp,
    );

    // `eventDate` is deliberately omitted: the PO approved creating lots for
    // past events, while the Phase 3A validator would reject that date.
    final lotValidation = OperationalLotValidator.validateFields(
      quoteId: lot.quoteId,
      number: lot.number,
      status: lot.status,
      eventName: lot.eventName,
      clientName: lot.clientName,
      venueName: lot.venueName,
      responsibleTeamMemberId: lot.responsibleTeamMemberId,
      hasActiveResponsible: hasActiveResponsible,
    );
    errors.addAll(lotValidation.errors);

    final checklistItems =
        LotChecklistGenerator.generate(
              lotId: lotId,
              profile: LotChecklistProfile(
                hasEquipment: equipmentItems.isNotEmpty,
                hasTeam: teamMembers.isNotEmpty,
                hasVehicles: vehicles.isNotEmpty,
              ),
              at: timestamp,
            )
            // The generator reuses placeholder ids; re-key them so the PK never
            // collides across lots.
            .map((item) => item.copyWith(id: _uuid.v7()))
            .toList(growable: false);
    for (final item in checklistItems) {
      final validation = LotChecklistItemValidator.validate(item);
      if (!validation.isValid) {
        errors.addAll(validation.errors);
      }
    }

    if (errors.isNotEmpty) {
      return OperationalLotCreationResult.validationFailed(
        List.unmodifiable(errors),
      );
    }

    try {
      final persisted = await _lotRepository.createLot(
        year: year,
        lot: lot,
        equipmentItems: equipmentItems,
        teamMembers: teamMembers,
        vehicles: vehicles,
        checklistItems: checklistItems,
      );
      return OperationalLotCreationResult.success(persisted);
    } catch (_) {
      return OperationalLotCreationResult.failure();
    }
  }

  /// Validates a status change against the single transition matrix and
  /// persists it only when allowed.
  ///
  /// When a status-history repository is configured (FASE 3F), the change is
  /// also recorded in `lot_status_history` (audit trail). The history write is
  /// best-effort: a failure to record it never fails the already-validated
  /// transition.
  Future<OperationalLotTransitionResult> transition({
    required String id,
    required OperationalLotStatus to,
    DateTime? now,
    String? responsibleTeamMemberId,
    String? observation,
  }) async {
    final lot = await _lotRepository.findById(id);
    if (lot == null) {
      return OperationalLotTransitionResult.notFound();
    }

    if (!OperationalLotStatusTransitions.canTransition(lot.status, to)) {
      return OperationalLotTransitionResult.invalidTransition(lot.status, to);
    }

    final timestamp = now ?? _clock();
    final updated = lot.copyWith(
      status: to,
      updatedAt: timestamp,
      finalizedAt: to == OperationalLotStatus.finalized ? timestamp : null,
      cancelledAt: to == OperationalLotStatus.cancelled ? timestamp : null,
      clearFinalizedAt:
          to != OperationalLotStatus.finalized && lot.finalizedAt != null,
      clearCancelledAt:
          to != OperationalLotStatus.cancelled && lot.cancelledAt != null,
      createdAt: lot.createdAt,
    );

    try {
      await _lotRepository.update(updated);
      await _recordHistory(
        lotId: lot.id,
        from: lot.status,
        to: to,
        changedAt: timestamp,
        responsibleTeamMemberId: responsibleTeamMemberId,
        observation: observation,
      );
      return OperationalLotTransitionResult.success(updated, lot.status, to);
    } catch (_) {
      return OperationalLotTransitionResult.failure();
    }
  }

  Future<void> _recordHistory({
    required String lotId,
    required OperationalLotStatus from,
    required OperationalLotStatus to,
    required DateTime changedAt,
    String? responsibleTeamMemberId,
    String? observation,
  }) async {
    final historyRepository = _historyRepository;
    if (historyRepository == null) {
      return;
    }
    try {
      await historyRepository.insert(
        LotStatusHistoryEntry(
          id: _uuid.v7(),
          lotId: lotId,
          fromStatus: from,
          toStatus: to,
          changedAt: changedAt,
          responsibleTeamMemberId: responsibleTeamMemberId,
          observation: observation,
          createdAt: changedAt,
        ),
      );
    } catch (_) {
      // Best-effort audit trail — never fails a validated transition.
    }
  }

  /// Cancels a lot. The matrix only allows `planned`/`preparing` →
  /// `cancelled`; no parallel rules.
  Future<OperationalLotTransitionResult> cancel(String id, {DateTime? now}) {
    return transition(id: id, to: OperationalLotStatus.cancelled, now: now);
  }

  Future<OperationalLot?> findById(String id) => _lotRepository.findById(id);

  Future<List<OperationalLot>> listByQuoteId(String quoteId) =>
      _lotRepository.listByQuoteId(quoteId);

  Future<List<OperationalLot>> listByStatus(OperationalLotStatus status) =>
      _lotRepository.listByStatus(status);

  Future<List<OperationalLot>> listAll() => _lotRepository.listAll();

  Future<List<LotEquipmentItem>> _buildEquipmentItems({
    required String quoteId,
    required String lotId,
    required DateTime at,
    required List<String> errors,
  }) async {
    final items = <LotEquipmentItem>[];
    final rows = await _quoteEquipmentRepository.listByQuoteId(quoteId);
    for (final row in rows) {
      final equipment = await _equipmentRepository.findById(row.equipmentId);
      if (equipment == null) {
        errors.add('$quoteEquipmentMissingError (${row.equipmentId})');
        continue;
      }
      final item = LotEquipmentItem(
        id: _uuid.v7(),
        lotId: lotId,
        equipmentId: equipment.id,
        equipmentName: equipment.name,
        plannedQuantity: row.quantity,
        createdAt: at,
        updatedAt: at,
      );
      final validation = LotEquipmentItemValidator.validate(item);
      if (!validation.isValid) {
        errors.addAll(validation.errors);
      }
      items.add(item);
    }
    return items;
  }

  Future<List<LotTeamMember>> _buildTeamMembers({
    required String quoteId,
    required String lotId,
    required String? responsibleTeamMemberId,
    required DateTime at,
    required List<String> errors,
  }) async {
    final members = <LotTeamMember>[];
    final rows = await _quoteTeamRepository.listByQuoteId(quoteId);
    for (final row in rows) {
      final member = await _teamMemberRepository.findById(row.teamMemberId);
      if (member == null) {
        errors.add('$quoteTeamMemberMissingError (${row.teamMemberId})');
        continue;
      }
      final role = await _teamRoleRepository.findById(row.roleId);
      if (role == null) {
        errors.add('$quoteTeamRoleMissingError (${row.roleId})');
        continue;
      }
      final lotMember = LotTeamMember(
        id: _uuid.v7(),
        lotId: lotId,
        teamMemberId: member.id,
        roleId: role.id,
        name: member.name,
        roleName: role.name,
        dailyRate: row.dailyRate,
        professionalRating: member.professionalRating,
        isResponsible: member.id == responsibleTeamMemberId,
        createdAt: at,
      );
      final validation = LotTeamMemberValidator.validate(lotMember);
      if (!validation.isValid) {
        errors.addAll(validation.errors);
      }
      members.add(lotMember);
    }
    return members;
  }

  Future<List<LotVehicle>> _buildVehicles({
    required String quoteId,
    required String lotId,
    required DateTime at,
    required List<String> errors,
  }) async {
    final vehicles = <LotVehicle>[];
    final rows = await _quoteVehicleRepository.listByQuoteId(quoteId);
    for (final row in rows) {
      final vehicle = await _vehicleRepository.findById(row.vehicleId);
      if (vehicle == null) {
        errors.add('$quoteVehicleMissingError (${row.vehicleId})');
        continue;
      }
      final lotVehicle = LotVehicle(
        id: _uuid.v7(),
        lotId: lotId,
        vehicleId: vehicle.id,
        plate: vehicle.plate,
        driverTeamMemberId: row.driverTeamMemberId,
        plannedDepartureAt: row.plannedDepartureAt,
        plannedReturnAt: row.plannedReturnAt,
        notes: row.notes,
        createdAt: at,
        updatedAt: at,
      );
      final validation = LotVehicleValidator.validate(lotVehicle);
      if (!validation.isValid) {
        errors.addAll(validation.errors);
      }
      vehicles.add(lotVehicle);
    }
    return vehicles;
  }

  /// Placeholder number used while validating the lot before persistence; the
  /// definitive sequence is assigned inside the creation transaction.
  static String _previewNumber(int year) => 'LOT-$year-0000';
}
