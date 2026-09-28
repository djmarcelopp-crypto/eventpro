import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/lot_status_history_entry.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_lot_checklist_item_repository.dart';
import 'fakes/fake_lot_equipment_item_repository.dart';
import 'fakes/fake_lot_movement_repository.dart';
import 'fakes/fake_lot_status_history_repository.dart';
import 'fakes/fake_lot_team_member_repository.dart';
import 'fakes/fake_operational_lot_repository.dart';
import 'operations_test_helpers.dart';
import 'operations_ui_helpers.dart';
import 'providers/operations_provider_overrides.dart';

/// Returns the history newest-first, forcing the timeline to apply its own
/// chronological ordering instead of relying on the repository.
class _NewestFirstStatusHistoryRepository
    extends FakeLotStatusHistoryRepository {
  _NewestFirstStatusHistoryRepository({super.initialItems});

  @override
  Future<List<LotStatusHistoryEntry>> listByLotId(String lotId) async {
    final sorted = await super.listByLotId(lotId);
    return sorted.reversed.toList(growable: false);
  }
}

/// Scopes a finder to the HISTÓRICO block, so assertions are not satisfied by
/// the same values rendered elsewhere (team section, movements section…).
Finder _inHistory(Finder matching) => find.descendant(
  of: find.byKey(const Key('operational_lot_history_list')),
  matching: matching,
);

/// Brings the control into the viewport and attempts a tap on it.
///
/// A disabled control is not hit-testable, so `warnIfMissed` is off: the
/// meaningful proof is the null `onTap` (asserted separately) plus the
/// untouched persisted state.
Future<void> _attemptTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder, warnIfMissed: false);
  await tester.pumpAndSettle();
}

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  late FakeOperationalLotRepository lotRepository;
  late FakeLotEquipmentItemRepository equipmentItemRepository;
  late FakeLotChecklistItemRepository checklistItemRepository;
  late FakeLotStatusHistoryRepository statusHistoryRepository;
  late FakeLotMovementRepository movementRepository;
  late FakeLotTeamMemberRepository lotTeamMemberRepository;

  setUp(() {
    lotRepository = FakeOperationalLotRepository();
    equipmentItemRepository = FakeLotEquipmentItemRepository();
    checklistItemRepository = FakeLotChecklistItemRepository();
    statusHistoryRepository = FakeLotStatusHistoryRepository();
    movementRepository = FakeLotMovementRepository();
    lotTeamMemberRepository = FakeLotTeamMemberRepository();
  });

  Future<void> pumpDetail(WidgetTester tester, String lotId) {
    return pumpOperationsApp(
      tester,
      overrides: operationsProviderOverrides(
        lotRepository: lotRepository,
        equipmentItemRepository: equipmentItemRepository,
        checklistItemRepository: checklistItemRepository,
        statusHistoryRepository: statusHistoryRepository,
        movementRepository: movementRepository,
        teamMemberRepository: lotTeamMemberRepository,
        clock: () => fixedNow,
      ),
      initialLocation: AppRoutes.operationsLotDetail(lotId),
    );
  }

  group('HARDENING — bloqueio visual em lote fechado', () {
    const stepperFields = ['separation', 'check', 'departure', 'return'];

    testWidgets('lote FINALIZADO desabilita os steppers de equipamento', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.finalized,
        ),
      );
      equipmentItemRepository.insert(
        buildLotEquipmentItem(id: 'lei-1', lotId: 'lot-1', plannedQuantity: 10),
      );

      await pumpDetail(tester, 'lot-1');

      expect(
        find.byKey(const Key('operational_lot_equipment_locked_notice')),
        findsOneWidget,
      );
      expect(find.text('LOTE FINALIZADO — somente leitura'), findsOneWidget);

      for (final field in stepperFields) {
        expect(
          tester
              .widget<InkWell>(
                find.byKey(Key('equipment_${field}_lei-1_minus')),
              )
              .onTap,
          isNull,
          reason: '$field/minus should be inert',
        );
        expect(
          tester
              .widget<InkWell>(
                find.byKey(Key('equipment_${field}_lei-1_plus')),
              )
              .onTap,
          isNull,
          reason: '$field/plus should be inert',
        );
      }

      // Tapping an inert control must not reach the service.
      await _attemptTap(
        tester,
        find.byKey(const Key('equipment_separation_lei-1_plus')),
      );

      expect(
        (await equipmentItemRepository.findById('lei-1'))!.separatedQuantity,
        0,
      );
    });

    testWidgets('lote CANCELADO desabilita os steppers de equipamento', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.cancelled,
        ),
      );
      equipmentItemRepository.insert(
        buildLotEquipmentItem(id: 'lei-1', lotId: 'lot-1', plannedQuantity: 10),
      );

      await pumpDetail(tester, 'lot-1');

      expect(
        find.byKey(const Key('operational_lot_equipment_locked_notice')),
        findsOneWidget,
      );
      expect(find.text('LOTE CANCELADO — somente leitura'), findsOneWidget);
      expect(
        tester
            .widget<InkWell>(
              find.byKey(const Key('equipment_separation_lei-1_plus')),
            )
            .onTap,
        isNull,
      );

      await _attemptTap(
        tester,
        find.byKey(const Key('equipment_check_lei-1_plus')),
      );

      expect(
        (await equipmentItemRepository.findById('lei-1'))!.checkedQuantity,
        0,
      );
    });

    testWidgets('lote FINALIZADO desabilita o checklist', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.finalized,
        ),
      );
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-1', lotId: 'lot-1'),
      );

      await pumpDetail(tester, 'lot-1');

      expect(
        find.byKey(const Key('operational_lot_checklist_locked_notice')),
        findsOneWidget,
      );
      expect(find.text('LOTE FINALIZADO — somente leitura'), findsOneWidget);
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('checklist_item_lci-1')))
            .onTap,
        isNull,
      );

      await _attemptTap(tester, find.byKey(const Key('checklist_item_lci-1')));

      expect(
        (await checklistItemRepository.findById('lci-1'))!.isDone,
        isFalse,
      );
    });

    testWidgets('lote CANCELADO desabilita o checklist', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.cancelled,
        ),
      );
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-1', lotId: 'lot-1'),
      );

      await pumpDetail(tester, 'lot-1');

      expect(
        find.byKey(const Key('operational_lot_checklist_locked_notice')),
        findsOneWidget,
      );
      expect(find.text('LOTE CANCELADO — somente leitura'), findsOneWidget);
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('checklist_item_lci-1')))
            .onTap,
        isNull,
      );
    });

    testWidgets('lote PLANEJADO mantém os controles habilitados', (
      tester,
    ) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      equipmentItemRepository.insert(
        buildLotEquipmentItem(id: 'lei-1', lotId: 'lot-1', plannedQuantity: 10),
      );
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-1', lotId: 'lot-1'),
      );

      await pumpDetail(tester, 'lot-1');

      expect(
        find.byKey(const Key('operational_lot_equipment_locked_notice')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('operational_lot_checklist_locked_notice')),
        findsNothing,
      );
      expect(
        tester
            .widget<InkWell>(
              find.byKey(const Key('equipment_separation_lei-1_plus')),
            )
            .onTap,
        isNotNull,
      );
      expect(
        tester
            .widget<InkWell>(find.byKey(const Key('checklist_item_lci-1')))
            .onTap,
        isNotNull,
      );

      // The checklist section sits below the fold once the equipment section
      // renders, so the row must be brought into the viewport before tapping.
      final checklistRow = find.byKey(const Key('checklist_item_lci-1'));
      await tester.ensureVisible(checklistRow);
      await tester.pumpAndSettle();
      await tester.tap(checklistRow);
      await tester.pumpAndSettle();

      expect(
        (await checklistItemRepository.findById('lci-1'))!.isDone,
        isTrue,
      );
    });
  });

  group('HARDENING — confirmação ao cancelar o lote', () {
    testWidgets('cancelar exige confirmação explícita', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));

      await pumpDetail(tester, 'lot-1');

      await tester.tap(find.text('Cancelar lote'));
      await tester.pumpAndSettle();

      expect(find.text('Cancelar lote?'), findsOneWidget);
      expect(
        find.text('Esta operação não poderá ser desfeita.'),
        findsOneWidget,
      );
      expect(find.text('CANCELAR'), findsOneWidget);
      expect(find.text('CONFIRMAR CANCELAMENTO'), findsOneWidget);
    });

    testWidgets('descartar o diálogo não altera o lote', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));

      await pumpDetail(tester, 'lot-1');

      await tester.tap(find.text('Cancelar lote'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('operational_lot_cancel_dialog_dismiss')),
      );
      await tester.pumpAndSettle();

      expect(
        (await lotRepository.findById('lot-1'))!.status,
        OperationalLotStatus.planned,
      );
      expect(find.text('Cancelar lote?'), findsNothing);
    });

    testWidgets('confirmar cancela o lote e usa o feedback padrão', (
      tester,
    ) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));

      await pumpDetail(tester, 'lot-1');

      await tester.tap(find.text('Cancelar lote'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('operational_lot_cancel_dialog_confirm')),
      );
      await tester.pumpAndSettle();

      expect(
        (await lotRepository.findById('lot-1'))!.status,
        OperationalLotStatus.cancelled,
      );
      expect(find.text('Lote cancelado.'), findsOneWidget);
    });

    testWidgets('transição de status usa AppSnackbar', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));

      await pumpDetail(tester, 'lot-1');

      await tester.tap(find.text('Iniciar preparação'));
      await tester.pumpAndSettle();

      expect(
        (await lotRepository.findById('lot-1'))!.status,
        OperationalLotStatus.preparing,
      );
      expect(find.text('Status atualizado: Em preparação'), findsOneWidget);
    });
  });

  group('HARDENING — histórico na timeline', () {
    testWidgets('mostra criação, transição, data/hora e responsável', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.preparing,
          createdAt: DateTime(2026, 8, 1, 9, 15),
        ),
      );
      lotTeamMemberRepository.insert(
        buildLotTeamMember(
          id: 'ltm-1',
          lotId: 'lot-1',
          teamMemberId: 'tm-1',
          name: 'João Souza',
        ),
      );
      statusHistoryRepository.insert(
        buildLotStatusHistoryEntry(
          id: 'lsh-1',
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.planned,
          toStatus: OperationalLotStatus.preparing,
          changedAt: DateTime(2026, 8, 1, 14, 30),
          responsibleTeamMemberId: 'tm-1',
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('HISTÓRICO'), findsOneWidget);
      expect(
        find.byKey(const Key('operational_lot_history_list')),
        findsOneWidget,
      );
      expect(find.text('Lote criado'), findsOneWidget);
      expect(find.text('Planejado → Em preparação'), findsOneWidget);
      expect(_inHistory(find.textContaining('09:15')), findsOneWidget);
      expect(_inHistory(find.textContaining('14:30')), findsOneWidget);
      expect(_inHistory(find.textContaining('João Souza')), findsOneWidget);
    });

    testWidgets('respeita a ordem cronológica mesmo com origem fora de ordem', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.ready,
          createdAt: DateTime(2026, 8, 1, 9, 0),
        ),
      );
      final unorderedRepository = _NewestFirstStatusHistoryRepository(
        initialItems: [
          buildLotStatusHistoryEntry(
            id: 'lsh-1',
            lotId: 'lot-1',
            fromStatus: OperationalLotStatus.planned,
            toStatus: OperationalLotStatus.preparing,
            changedAt: DateTime(2026, 8, 1, 14, 0),
          ),
          buildLotStatusHistoryEntry(
            id: 'lsh-2',
            lotId: 'lot-1',
            fromStatus: OperationalLotStatus.preparing,
            toStatus: OperationalLotStatus.ready,
            changedAt: DateTime(2026, 8, 1, 16, 0),
          ),
        ],
      );
      statusHistoryRepository = unorderedRepository;

      await pumpDetail(tester, 'lot-1');

      final created = tester.getTopLeft(find.text('Lote criado')).dy;
      final firstChange = tester
          .getTopLeft(find.text('Planejado → Em preparação'))
          .dy;
      final secondChange = tester
          .getTopLeft(find.text('Em preparação → Pronto'))
          .dy;

      expect(created, lessThan(firstChange));
      expect(firstChange, lessThan(secondChange));
    });

    testWidgets('histórico de cancelamento aparece na timeline', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.cancelled,
          createdAt: DateTime(2026, 8, 1, 9, 0),
        ),
      );
      statusHistoryRepository.insert(
        buildLotStatusHistoryEntry(
          id: 'lsh-1',
          lotId: 'lot-1',
          fromStatus: OperationalLotStatus.planned,
          toStatus: OperationalLotStatus.cancelled,
          changedAt: DateTime(2026, 8, 1, 11, 45),
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('LOTE CANCELADO'), findsOneWidget);
      expect(find.text('Planejado → Cancelado'), findsOneWidget);
      expect(_inHistory(find.textContaining('11:45')), findsOneWidget);
    });

    testWidgets('movimentos registrados entram no histórico', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.inOperation,
          createdAt: DateTime(2026, 8, 1, 9, 0),
        ),
      );
      movementRepository.insert(
        buildLotMovement(
          id: 'lm-1',
          lotId: 'lot-1',
          kind: LotMovementKind.departure,
          occurredAt: DateTime(2026, 8, 1, 18, 0),
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('Movimento: Saída'), findsOneWidget);
      expect(_inHistory(find.textContaining('18:00')), findsOneWidget);
    });
  });
}
