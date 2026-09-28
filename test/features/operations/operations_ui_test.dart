import 'dart:async';

import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/operations/models/lot_movement_kind.dart';
import 'package:eventpro/features/operations/models/operational_lot.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../equipment/fakes/fake_equipment_repository.dart';
import '../equipment/fakes/fake_quote_equipment_repository.dart';
import '../logistics/fakes/fake_quote_vehicle_repository.dart';
import '../logistics/fakes/fake_vehicle_repository.dart';
import '../quotes/fakes/fake_quote_repository.dart';
import '../team/fakes/fake_quote_team_repository.dart';
import '../team/fakes/fake_team_member_repository.dart';
import '../team/fakes/fake_team_role_repository.dart';
import 'fakes/fake_lot_checklist_item_repository.dart';
import 'fakes/fake_lot_equipment_item_repository.dart';
import 'fakes/fake_lot_movement_repository.dart';
import 'fakes/fake_lot_team_member_repository.dart';
import 'fakes/fake_lot_vehicle_repository.dart';
import 'fakes/fake_operational_lot_repository.dart';
import 'operations_test_helpers.dart';
import 'operations_ui_helpers.dart';
import 'providers/operations_provider_overrides.dart';
import 'providers/operations_provider_test_helpers.dart';

class _BlockingLotRepository extends FakeOperationalLotRepository {
  _BlockingLotRepository(this.gate);

  final Completer<void> gate;

  @override
  Future<List<OperationalLot>> listAll() async {
    await gate.future;
    return super.listAll();
  }
}

void main() {
  final fixedNow = DateTime(2026, 8, 1, 12);

  group('OPERAÇÕES DOS EVENTOS — lista premium', () {
    testWidgets('mostra loading enquanto carrega', (tester) async {
      final gate = Completer<void>();
      final lotRepository = _BlockingLotRepository(gate);

      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
        settle: false,
      );

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(find.text('Carregando...'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Nenhuma operação de evento criada.'), findsOneWidget);
    });

    testWidgets('mostra empty state com ação de novo lote', (tester) async {
      final lotRepository = FakeOperationalLotRepository();
      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
      );

      expect(find.text('OPERAÇÕES DOS EVENTOS'), findsOneWidget);
      expect(find.text('Nenhuma operação de evento criada.'), findsOneWidget);
      expect(find.text('+ NOVA OPERAÇÃO'), findsOneWidget);
    });

    testWidgets('mostra erro com retry', (tester) async {
      final lotRepository = FakeOperationalLotRepository();
      lotRepository.shouldFailOnNextListAll = true;

      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
      );

      expect(find.text('Algo deu errado'), findsOneWidget);
      expect(find.text('Tentar novamente'), findsOneWidget);
    });

    testWidgets('mostra summary cards com contagens reais', (tester) async {
      final lotRepository = FakeOperationalLotRepository();
      lotRepository.insert(
        buildOperationalLot(id: 'lot-1', status: OperationalLotStatus.planned),
      );
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-2',
          number: 'LOT-2026-0002',
          status: OperationalLotStatus.preparing,
        ),
      );
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-3',
          number: 'LOT-2026-0003',
          status: OperationalLotStatus.ready,
        ),
      );

      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
      );

      expect(find.text('OPERAÇÕES DOS EVENTOS • 3'), findsOneWidget);
      expect(find.text('PLANEJADOS'), findsOneWidget);
      expect(find.text('EM PREPARAÇÃO'), findsNWidgets(2));
      expect(find.text('PRONTOS'), findsOneWidget);
    });

    testWidgets(
      'lista compacta mostra número, evento, cliente, data e status',
      (tester) async {
        final lotRepository = FakeOperationalLotRepository();
        lotRepository.insert(
          buildOperationalLot(
            id: 'lot-1',
            number: 'LOT-2026-0001',
            eventName: 'Casamento Ana & João',
            clientName: 'Maria Silva',
            eventDate: DateTime(2026, 9, 21),
            venueName: 'Espaço Villa',
            status: OperationalLotStatus.preparing,
          ),
        );

        await pumpOperationsApp(
          tester,
          overrides: operationsProviderOverrides(
            lotRepository: lotRepository,
            clock: () => fixedNow,
          ),
        );

        expect(find.text('LOT-2026-0001'), findsOneWidget);
        expect(find.text('Casamento Ana & João'), findsOneWidget);
        expect(find.textContaining('Maria Silva'), findsOneWidget);
        expect(find.textContaining('21/09/2026'), findsOneWidget);
        expect(find.text('EM PREPARAÇÃO'), findsNWidgets(2));
      },
    );

    testWidgets('paginação controla a lista (não carrega tudo em memória', (
      tester,
    ) async {
      final lotRepository = FakeOperationalLotRepository();
      for (var i = 1; i <= 25; i++) {
        lotRepository.insert(
          buildOperationalLot(
            id: 'lot-$i',
            number: 'LOT-2026-${i.toString().padLeft(4, '0')}',
          ),
        );
      }

      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
      );

      Finder scroll() => find
          .descendant(
            of: find.byKey(const Key('operational_lots_scroll')),
            matching: find.byType(Scrollable),
          )
          .first;

      await tester.scrollUntilVisible(
        find.byKey(const Key('operational_lots_pagination_next')),
        300,
        scrollable: scroll(),
      );

      expect(find.text('1–20 de 25'), findsOneWidget);
      expect(find.text('LOT-2026-0001'), findsNothing);

      await tester.tap(
        find.byKey(const Key('operational_lots_pagination_next')),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('operational_lots_pagination_previous')),
        300,
        scrollable: scroll(),
      );

      expect(find.text('21–25 de 25'), findsOneWidget);
      expect(find.text('LOT-2026-0021'), findsOneWidget);
      expect(find.text('LOT-2026-0001'), findsNothing);

      await tester.tap(
        find.byKey(const Key('operational_lots_pagination_previous')),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('operational_lots_pagination_next')),
        300,
        scrollable: scroll(),
      );

      expect(find.text('1–20 de 25'), findsOneWidget);
    });

    testWidgets('filtro por status mostra somente o status selecionado', (
      tester,
    ) async {
      final lotRepository = FakeOperationalLotRepository();
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          number: 'LOT-2026-0001',
          status: OperationalLotStatus.planned,
        ),
      );
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-2',
          number: 'LOT-2026-0002',
          status: OperationalLotStatus.ready,
        ),
      );

      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
      );

      await tester.tap(find.byKey(const Key('operational_lots_filter_status')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Planejado').last);
      await tester.pumpAndSettle();

      expect(find.text('LOT-2026-0001'), findsOneWidget);
      expect(find.text('LOT-2026-0002'), findsNothing);
    });

    testWidgets(
      'busca filtra por campos suportados (número/evento/cliente/local)',
      (tester) async {
        final lotRepository = FakeOperationalLotRepository();
        lotRepository.insert(
          buildOperationalLot(
            id: 'lot-1',
            number: 'LOT-2026-0001',
            eventName: 'Casamento Ana & João',
          ),
        );
        lotRepository.insert(
          buildOperationalLot(
            id: 'lot-2',
            number: 'LOT-2026-0002',
            eventName: 'Formatura XPTO',
          ),
        );

        await pumpOperationsApp(
          tester,
          overrides: operationsProviderOverrides(
            lotRepository: lotRepository,
            clock: () => fixedNow,
          ),
        );

        await tester.enterText(
          find.byKey(const Key('operational_lots_filter_search')),
          'Casamento',
        );
        await tester.pumpAndSettle();

        expect(find.text('LOT-2026-0001'), findsOneWidget);
        expect(find.text('LOT-2026-0002'), findsNothing);

        await tester.enterText(
          find.byKey(const Key('operational_lots_filter_search')),
          'inexistente',
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Nenhuma operação corresponde aos filtros'),
          findsOneWidget,
        );
      },
    );
  });

  group('NOVA OPERAÇÃO (NOVO LOTE OPERACIONAL)', () {
    late FakeOperationalLotRepository lotRepository;
    late FakeQuoteRepository quoteRepository;
    late FakeQuoteEquipmentRepository quoteEquipmentRepository;
    late FakeEquipmentRepository equipmentRepository;
    late FakeQuoteTeamRepository quoteTeamRepository;
    late FakeTeamMemberRepository teamMemberRepository;
    late FakeTeamRoleRepository teamRoleRepository;
    late FakeQuoteVehicleRepository quoteVehicleRepository;
    late FakeVehicleRepository vehicleRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
      quoteRepository = FakeQuoteRepository();
      quoteEquipmentRepository = FakeQuoteEquipmentRepository();
      equipmentRepository = FakeEquipmentRepository();
      quoteTeamRepository = FakeQuoteTeamRepository();
      teamMemberRepository = FakeTeamMemberRepository();
      teamRoleRepository = FakeTeamRoleRepository();
      quoteVehicleRepository = FakeQuoteVehicleRepository();
      vehicleRepository = FakeVehicleRepository();
    });

    List<Override> overrides() => operationsProviderOverrides(
      lotRepository: lotRepository,
      quoteRepository: quoteRepository,
      quoteEquipmentRepository: quoteEquipmentRepository,
      equipmentRepository: equipmentRepository,
      quoteTeamRepository: quoteTeamRepository,
      memberRepository: teamMemberRepository,
      teamRoleRepository: teamRoleRepository,
      quoteVehicleRepository: quoteVehicleRepository,
      vehicleRepository: vehicleRepository,
      clock: () => fixedNow,
    );

    testWidgets('cria lote a partir de orçamento aprovado', (tester) async {
      quoteRepository = FakeQuoteRepository(
        initialQuotes: [buildApprovedQuote()],
      );
      await seedFullQuoteRepositories(
        quoteEquipmentRepository: quoteEquipmentRepository,
        equipmentRepository: equipmentRepository,
        quoteTeamRepository: quoteTeamRepository,
        teamMemberRepository: teamMemberRepository,
        teamRoleRepository: teamRoleRepository,
        quoteVehicleRepository: quoteVehicleRepository,
        vehicleRepository: vehicleRepository,
      );

      await pumpOperationsApp(tester, overrides: overrides());

      await tester.tap(find.byKey(const Key('operational_lots_new_button')));
      await tester.pumpAndSettle();

      expect(find.text('SELECIONE O ORÇAMENTO'), findsOneWidget);
      expect(find.text('ORC-2026-0001'), findsOneWidget);
      expect(find.text('Casamento Ana & João'), findsOneWidget);

      await tester.tap(
        find.byKey(const Key('new_operational_lot_quote_quote-1')),
      );
      await tester.pumpAndSettle();

      expect(find.text('CONFIRMAR DADOS'), findsOneWidget);
      expect(find.text('Caixa de Som'), findsOneWidget);
      expect(find.text('× 4'), findsOneWidget);
      expect(find.text('João Souza'), findsNWidgets(2));
      expect(find.text('Técnico de Áudio'), findsOneWidget);
      expect(find.text('ABC1D23'), findsOneWidget);

      await tester.tap(find.byKey(const Key('new_operational_lot_create')));
      await tester.pumpAndSettle();

      // FASE 5: após criar, cai direto na ficha do lote — sem lista
      // intermediária.
      expect(
        find.byKey(const Key('operational_lot_detail_scroll')),
        findsOneWidget,
      );
      expect(find.text('LOT-2026-0001'), findsOneWidget);
      expect(find.text('PLANEJADO'), findsWidgets);
    });

    testWidgets('com quoteId informado abre direto na confirmação', (
      tester,
    ) async {
      quoteRepository = FakeQuoteRepository(
        initialQuotes: [buildApprovedQuote()],
      );
      await seedFullQuoteRepositories(
        quoteEquipmentRepository: quoteEquipmentRepository,
        equipmentRepository: equipmentRepository,
        quoteTeamRepository: quoteTeamRepository,
        teamMemberRepository: teamMemberRepository,
        teamRoleRepository: teamRoleRepository,
        quoteVehicleRepository: quoteVehicleRepository,
        vehicleRepository: vehicleRepository,
      );

      await pumpOperationsApp(
        tester,
        overrides: overrides(),
        initialLocation: AppRoutes.operationsLotNewWithQuote('quote-1'),
      );

      expect(find.text('CONFIRMAR DADOS'), findsOneWidget);
      expect(find.text('SELECIONE O ORÇAMENTO'), findsNothing);
      expect(find.text('Casamento Ana & João'), findsOneWidget);
      expect(find.textContaining('Maria Silva'), findsOneWidget);
      expect(find.text('Caixa de Som'), findsOneWidget);
      expect(find.text('ABC1D23'), findsOneWidget);
    });

    testWidgets('não apresenta orçamentos não aprovados', (tester) async {
      quoteRepository = FakeQuoteRepository(initialQuotes: [buildDraftQuote()]);

      await pumpOperationsApp(tester, overrides: overrides());

      await tester.tap(find.byKey(const Key('operational_lots_new_button')));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Nenhum orçamento aprovado disponível. '
          'Aprove um orçamento antes de criar um lote.',
        ),
        findsOneWidget,
      );
      expect(find.text('ORC-2026-0001'), findsNothing);
    });
  });

  group('DETALHE DO LOTE — dados reais', () {
    late FakeOperationalLotRepository lotRepository;
    late FakeLotEquipmentItemRepository equipmentItemRepository;
    late FakeLotTeamMemberRepository teamMemberRepository;
    late FakeLotVehicleRepository lotVehicleRepository;
    late FakeLotChecklistItemRepository checklistItemRepository;
    late FakeLotMovementRepository movementRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
      equipmentItemRepository = FakeLotEquipmentItemRepository();
      teamMemberRepository = FakeLotTeamMemberRepository();
      lotVehicleRepository = FakeLotVehicleRepository();
      checklistItemRepository = FakeLotChecklistItemRepository();
      movementRepository = FakeLotMovementRepository();
    });

    Future<void> pumpDetail(WidgetTester tester, String lotId) {
      return pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          equipmentItemRepository: equipmentItemRepository,
          teamMemberRepository: teamMemberRepository,
          lotVehicleRepository: lotVehicleRepository,
          checklistItemRepository: checklistItemRepository,
          movementRepository: movementRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail(lotId),
        surfaceSize: const Size(1280, 2400),
      );
    }

    testWidgets('mostra header, timeline e progresso', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          number: 'LOT-2026-0001',
          eventName: 'Casamento Ana & João',
          clientName: 'Maria Silva',
          venueName: 'Espaço Villa',
          status: OperationalLotStatus.preparing,
        ),
      );
      teamMemberRepository.insert(
        buildLotTeamMember(
          id: 'ltm-1',
          lotId: 'lot-1',
          name: 'João Souza',
          isResponsible: true,
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('LOT-2026-0001'), findsOneWidget);
      expect(find.text('EM PREPARAÇÃO'), findsOneWidget);
      expect(find.text('João Souza'), findsNWidgets(2));
      expect(find.text('SEPARAÇÃO'), findsOneWidget);
      expect(find.text('PROGRESSO'), findsOneWidget);
      expect(find.text('PROGRESSO GERAL'), findsOneWidget);
    });

    testWidgets('mostra equipamentos com quantidades planejadas/separadas', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.preparing,
        ),
      );
      equipmentItemRepository.insert(
        buildLotEquipmentItem(
          id: 'lei-1',
          lotId: 'lot-1',
          equipmentName: 'Caixa de Som',
          plannedQuantity: 10,
          separatedQuantity: 4,
          checkedQuantity: 2,
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('Caixa de Som'), findsOneWidget);
      expect(find.text('PLANEJADO'), findsNWidgets(2));
      expect(find.text('SEPARADO'), findsOneWidget);
      expect(find.text('CONFERIDO'), findsOneWidget);
      expect(find.text('SAÍDA'), findsOneWidget);
      expect(find.text('RETORNO'), findsNWidgets(2));
      expect(find.text('10'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('PENDENTE'), findsOneWidget);
      expect(find.text('DIVERGÊNCIA'), findsNothing);
    });

    testWidgets(
      'mostra equipe com snapshot (nome, função, diária, avaliação)',
      (tester) async {
        lotRepository.insert(buildOperationalLot(id: 'lot-1'));
        teamMemberRepository.insert(
          buildLotTeamMember(
            id: 'ltm-1',
            lotId: 'lot-1',
            name: 'João Souza',
            roleName: 'Técnico de Áudio',
            dailyRate: 45000,
            professionalRating: 5,
            isResponsible: true,
          ),
        );

        await pumpDetail(tester, 'lot-1');

        expect(find.text('João Souza'), findsNWidgets(2));
        expect(find.text('Técnico de Áudio'), findsOneWidget);
        expect(find.text('R\$ 450,00'), findsOneWidget);
        expect(find.text('⭐ 5'), findsOneWidget);
        expect(find.text('RESPONSÁVEL'), findsNWidgets(2));
      },
    );

    testWidgets('mostra veículos com placa, motorista e janela planejada', (
      tester,
    ) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      teamMemberRepository.insert(
        buildLotTeamMember(
          id: 'ltm-2',
          lotId: 'lot-1',
          teamMemberId: 'tm-2',
          name: 'Maria Santos',
        ),
      );
      lotVehicleRepository.insert(
        buildLotVehicle(
          id: 'lv-1',
          lotId: 'lot-1',
          plate: 'ABC1D23',
          driverTeamMemberId: 'tm-2',
          plannedDepartureAt: DateTime(2026, 3, 14, 8, 0),
          plannedReturnAt: DateTime(2026, 3, 14, 23, 0),
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('ABC1D23'), findsOneWidget);
      expect(find.textContaining('Maria Santos'), findsNWidgets(2));
      expect(find.textContaining('Saída'), findsOneWidget);
      expect(find.textContaining('Retorno'), findsOneWidget);
    });

    testWidgets('mostra checklist agrupado com progresso □/✓', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      checklistItemRepository.insert(
        buildLotChecklistItem(
          id: 'lci-1',
          lotId: 'lot-1',
          title: 'Documentação do evento conferida',
          isDone: true,
        ),
      );
      checklistItemRepository.insert(
        buildLotChecklistItem(
          id: 'lci-2',
          lotId: 'lot-1',
          title: 'Palco montado',
          isDone: false,
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('1/2 concluídos'), findsOneWidget);
      expect(find.text('Documentação do evento conferida'), findsOneWidget);
      expect(find.text('Palco montado'), findsOneWidget);
      expect(find.text('✓'), findsOneWidget);
      expect(find.text('□'), findsOneWidget);
    });

    testWidgets('mostra movimentos de saída e retorno', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      teamMemberRepository.insert(
        buildLotTeamMember(
          id: 'ltm-1',
          lotId: 'lot-1',
          teamMemberId: 'tm-1',
          name: 'João Souza',
        ),
      );
      lotVehicleRepository.insert(
        buildLotVehicle(id: 'lv-1', lotId: 'lot-1', plate: 'ABC1D23'),
      );
      movementRepository.insert(
        buildLotMovement(
          id: 'lm-1',
          lotId: 'lot-1',
          lotVehicleId: 'lv-1',
          kind: LotMovementKind.departure,
          responsibleTeamMemberId: 'tm-1',
        ),
      );
      movementRepository.insert(
        buildLotMovement(
          id: 'lm-2',
          lotId: 'lot-1',
          lotVehicleId: 'lv-1',
          kind: LotMovementKind.returning,
          responsibleTeamMemberId: 'tm-1',
          occurredAt: DateTime(2026, 3, 14, 23, 0),
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('SAÍDA'), findsOneWidget);
      expect(find.text('RETORNO'), findsOneWidget);
      expect(find.textContaining('SAÍDA —'), findsOneWidget);
      expect(find.textContaining('RETORNO —'), findsOneWidget);
      expect(find.text('ABC1D23'), findsNWidgets(3));
      expect(find.text('João Souza'), findsNWidgets(3));
    });
  });

  group('AÇÕES state-intelligent', () {
    late FakeOperationalLotRepository lotRepository;
    late FakeLotVehicleRepository lotVehicleRepository;
    late FakeLotMovementRepository movementRepository;
    late FakeLotTeamMemberRepository teamMemberRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
      lotVehicleRepository = FakeLotVehicleRepository();
      movementRepository = FakeLotMovementRepository();
      teamMemberRepository = FakeLotTeamMemberRepository();
    });

    Future<void> pumpDetail(WidgetTester tester, String lotId) {
      return pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          lotVehicleRepository: lotVehicleRepository,
          movementRepository: movementRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail(lotId),
        surfaceSize: const Size(1280, 1600),
      );
    }

    testWidgets('PLANEJADO mostra iniciar preparação e cancelar', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(id: 'lot-1', status: OperationalLotStatus.planned),
      );
      await pumpDetail(tester, 'lot-1');

      expect(find.text('Iniciar preparação'), findsOneWidget);
      expect(find.text('Cancelar lote'), findsOneWidget);

      await tester.tap(find.text('Iniciar preparação'));
      await tester.pumpAndSettle();

      expect(find.text('EM PREPARAÇÃO'), findsOneWidget);
      expect(find.text('Marcar como pronto'), findsOneWidget);
    });

    testWidgets('PRONTO não permite voltar e oferece saída', (tester) async {
      lotRepository.insert(
        buildOperationalLot(id: 'lot-1', status: OperationalLotStatus.ready),
      );
      await pumpDetail(tester, 'lot-1');

      expect(find.text('Iniciar operação'), findsOneWidget);
      expect(find.text('Registrar saída'), findsOneWidget);
      expect(find.text('Iniciar preparação'), findsNothing);
      expect(find.text('Cancelar lote'), findsNothing);
    });

    testWidgets('FINALIZADO somente visualização (sem ações)', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.finalized,
        ),
      );
      await pumpDetail(tester, 'lot-1');

      expect(find.text('Iniciar preparação'), findsNothing);
      expect(find.text('Iniciar operação'), findsNothing);
      expect(find.text('Registrar saída'), findsNothing);
      expect(find.text('Cancelar lote'), findsNothing);
    });

    testWidgets('CANCELADO somente visualização (sem ações)', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.cancelled,
        ),
      );
      await pumpDetail(tester, 'lot-1');

      expect(find.text('LOTE CANCELADO'), findsOneWidget);
      expect(find.text('Iniciar preparação'), findsNothing);
      expect(find.text('Cancelar lote'), findsNothing);
    });

    testWidgets('registra saída com veículo e exibe na movimentação', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.ready,
          responsibleTeamMemberId: 'tm-1',
        ),
      );
      teamMemberRepository.insert(
        buildLotTeamMember(
          id: 'ltm-1',
          lotId: 'lot-1',
          teamMemberId: 'tm-1',
          name: 'João Souza',
        ),
      );
      lotVehicleRepository.insert(
        buildLotVehicle(id: 'lv-1', lotId: 'lot-1', plate: 'ABC1D23'),
      );

      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          lotVehicleRepository: lotVehicleRepository,
          teamMemberRepository: teamMemberRepository,
          movementRepository: movementRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail('lot-1'),
        surfaceSize: const Size(1280, 1600),
      );

      await tester.tap(find.text('Registrar saída'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('operational_lot_movement_vehicle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('ABC1D23').last);
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('operational_lot_movement_confirm')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Saída registrada com sucesso.'), findsOneWidget);
      expect(find.text('SAÍDA'), findsOneWidget);
      expect(await movementRepository.listByLotId('lot-1'), hasLength(1));
    });
  });

  group('CHECKPOINT INTERATIVO — conferência de equipamentos', () {
    late FakeOperationalLotRepository lotRepository;
    late FakeLotEquipmentItemRepository equipmentItemRepository;
    late FakeLotChecklistItemRepository checklistItemRepository;
    late FakeLotVehicleRepository lotVehicleRepository;
    late FakeLotMovementRepository movementRepository;
    late FakeLotTeamMemberRepository teamMemberRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
      equipmentItemRepository = FakeLotEquipmentItemRepository();
      checklistItemRepository = FakeLotChecklistItemRepository();
      lotVehicleRepository = FakeLotVehicleRepository();
      movementRepository = FakeLotMovementRepository();
      teamMemberRepository = FakeLotTeamMemberRepository();
    });

    Future<void> pumpDetail(
      WidgetTester tester,
      String lotId, {
      Size surfaceSize = const Size(1280, 2400),
    }) {
      return pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          equipmentItemRepository: equipmentItemRepository,
          checklistItemRepository: checklistItemRepository,
          lotVehicleRepository: lotVehicleRepository,
          movementRepository: movementRepository,
          teamMemberRepository: teamMemberRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail(lotId),
        surfaceSize: surfaceSize,
      );
    }

    testWidgets('stepper atualiza separado/conferido e o progresso', (
      tester,
    ) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      equipmentItemRepository.insert(
        buildLotEquipmentItem(id: 'lei-1', lotId: 'lot-1', plannedQuantity: 10),
      );

      await pumpDetail(tester, 'lot-1');

      await tester.tap(
        find.byKey(const Key('equipment_separation_lei-1_plus')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('equipment_check_lei-1_plus')));
      await tester.pumpAndSettle();

      final item = (await equipmentItemRepository.findById('lei-1'))!;
      expect(item.separatedQuantity, 1);
      expect(item.checkedQuantity, 1);
      expect(find.text('PENDENTE'), findsNWidgets(1));
    });

    testWidgets('quantidade acima do planejado mostra feedback do service', (
      tester,
    ) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      equipmentItemRepository.insert(
        buildLotEquipmentItem(id: 'lei-1', lotId: 'lot-1', plannedQuantity: 2),
      );

      await pumpDetail(tester, 'lot-1');

      await tester.tap(
        find.byKey(const Key('equipment_separation_lei-1_plus')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('equipment_separation_lei-1_plus')),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('equipment_separation_lei-1_plus')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('A quantidade separada não pode exceder a planejada'),
        findsOneWidget,
      );
      expect(
        (await equipmentItemRepository.findById('lei-1'))!.separatedQuantity,
        2,
      );
    });
  });

  group('CHECKPOINT INTERATIVO — checklist', () {
    late FakeOperationalLotRepository lotRepository;
    late FakeLotChecklistItemRepository checklistItemRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
      checklistItemRepository = FakeLotChecklistItemRepository();
    });

    Future<void> pumpDetail(WidgetTester tester, String lotId) {
      return pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          checklistItemRepository: checklistItemRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail(lotId),
        surfaceSize: const Size(1280, 2400),
      );
    }

    testWidgets('tocar no item marca concluído e atualiza o progresso', (
      tester,
    ) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-1', lotId: 'lot-1'),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('0/1 concluídos'), findsOneWidget);

      await tester.tap(find.byKey(const Key('checklist_item_lci-1')));
      await tester.pumpAndSettle();

      expect(find.text('1/1 concluídos'), findsOneWidget);
      expect((await checklistItemRepository.findById('lci-1'))!.isDone, isTrue);
      expect(find.text('✓'), findsOneWidget);
      expect(find.text('□'), findsNothing);
    });

    testWidgets('tocar novamente desfaz a conclusão', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      checklistItemRepository.insert(
        buildLotChecklistItem(
          id: 'lci-1',
          lotId: 'lot-1',
          isDone: true,
          completedAt: fixedNow,
        ),
      );

      await pumpDetail(tester, 'lot-1');

      await tester.tap(find.byKey(const Key('checklist_item_lci-1')));
      await tester.pumpAndSettle();

      expect(find.text('0/1 concluídos'), findsOneWidget);
      expect(
        (await checklistItemRepository.findById('lci-1'))!.isDone,
        isFalse,
      );
    });

    testWidgets('lote finalizado desabilita o checklist sem chamar o service', (
      tester,
    ) async {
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

      // UI communicates the closed state instead of letting the operator tap
      // into a service rejection.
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

      await tester.tap(find.byKey(const Key('checklist_item_lci-1')));
      await tester.pumpAndSettle();

      expect(
        (await checklistItemRepository.findById('lci-1'))!.isDone,
        isFalse,
      );
    });
  });

  group('CHECKPOINT INTERATIVO — pendências', () {
    late FakeOperationalLotRepository lotRepository;
    late FakeLotEquipmentItemRepository equipmentItemRepository;
    late FakeLotChecklistItemRepository checklistItemRepository;
    late FakeLotVehicleRepository lotVehicleRepository;
    late FakeLotMovementRepository movementRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
      equipmentItemRepository = FakeLotEquipmentItemRepository();
      checklistItemRepository = FakeLotChecklistItemRepository();
      lotVehicleRepository = FakeLotVehicleRepository();
      movementRepository = FakeLotMovementRepository();
    });

    Future<void> pumpDetail(WidgetTester tester, String lotId) {
      return pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          equipmentItemRepository: equipmentItemRepository,
          checklistItemRepository: checklistItemRepository,
          lotVehicleRepository: lotVehicleRepository,
          movementRepository: movementRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail(lotId),
        surfaceSize: const Size(1280, 2400),
      );
    }

    testWidgets('mostra pendências reais de equipamento, checklist e saída', (
      tester,
    ) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      equipmentItemRepository.insert(
        buildLotEquipmentItem(id: 'lei-1', lotId: 'lot-1', plannedQuantity: 10),
      );
      checklistItemRepository.insert(
        buildLotChecklistItem(id: 'lci-1', lotId: 'lot-1'),
      );
      lotVehicleRepository.insert(buildLotVehicle(id: 'lv-1', lotId: 'lot-1'));

      await pumpDetail(tester, 'lot-1');

      expect(find.text('EQUIPAMENTOS • 1 item não conferido'), findsOneWidget);
      expect(find.text('CHECKLIST • 1 pendência'), findsOneWidget);
      expect(find.text('VEÍCULOS • 1 saída pendente'), findsOneWidget);
      expect(find.text('OPERAÇÃO PRONTA'), findsNothing);
    });

    testWidgets('sem pendências mostra OPERAÇÃO PRONTA', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      equipmentItemRepository.insert(
        buildLotEquipmentItem(
          id: 'lei-1',
          lotId: 'lot-1',
          plannedQuantity: 1,
          separatedQuantity: 1,
          checkedQuantity: 1,
        ),
      );
      checklistItemRepository.insert(
        buildLotChecklistItem(
          id: 'lci-1',
          lotId: 'lot-1',
          isDone: true,
          completedAt: fixedNow,
        ),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('OPERAÇÃO PRONTA'), findsOneWidget);
      expect(find.textContaining('itens não conferidos'), findsNothing);
    });
  });

  group('CHECKPOINT INTERATIVO — movimentos', () {
    late FakeOperationalLotRepository lotRepository;
    late FakeLotTeamMemberRepository teamMemberRepository;
    late FakeLotVehicleRepository lotVehicleRepository;
    late FakeLotMovementRepository movementRepository;
    late FakeLotEquipmentItemRepository equipmentItemRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
      teamMemberRepository = FakeLotTeamMemberRepository();
      lotVehicleRepository = FakeLotVehicleRepository();
      movementRepository = FakeLotMovementRepository();
      equipmentItemRepository = FakeLotEquipmentItemRepository();
    });

    Future<void> pumpDetail(WidgetTester tester, String lotId) {
      return pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          teamMemberRepository: teamMemberRepository,
          lotVehicleRepository: lotVehicleRepository,
          movementRepository: movementRepository,
          equipmentItemRepository: equipmentItemRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail(lotId),
        surfaceSize: const Size(1280, 2400),
      );
    }

    testWidgets(
      'saída com itens pendentes pede confirmação antes de registrar',
      (tester) async {
        lotRepository.insert(
          buildOperationalLot(id: 'lot-1', status: OperationalLotStatus.ready),
        );
        equipmentItemRepository.insert(
          buildLotEquipmentItem(
            id: 'lei-1',
            lotId: 'lot-1',
            plannedQuantity: 10,
          ),
        );
        lotVehicleRepository.insert(
          buildLotVehicle(id: 'lv-1', lotId: 'lot-1'),
        );

        await pumpDetail(tester, 'lot-1');

        await tester.tap(find.text('Registrar saída'));
        await tester.pumpAndSettle();

        expect(find.text('ATENÇÃO'), findsOneWidget);
        expect(
          find.textContaining('Existem itens ainda não conferidos'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('operational_lot_departure_pending_confirm')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('operational_lot_movement_confirm')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Saída registrada com sucesso.'), findsOneWidget);
        final movements = await movementRepository.listByLotId('lot-1');
        expect(movements.single.kind, LotMovementKind.departure);
      },
    );

    testWidgets('registra chegada e reflete na timeline', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.inOperation,
        ),
      );
      teamMemberRepository.insert(
        buildLotTeamMember(id: 'ltm-1', lotId: 'lot-1', name: 'João Souza'),
      );
      lotVehicleRepository.insert(
        buildLotVehicle(id: 'lv-1', lotId: 'lot-1', plate: 'ABC1D23'),
      );

      await pumpDetail(tester, 'lot-1');

      expect(find.text('Registrar chegada'), findsOneWidget);

      await tester.tap(find.text('Registrar chegada'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('operational_lot_movement_confirm')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chegada registrada com sucesso.'), findsOneWidget);
      expect(find.textContaining('CHEGADA —'), findsOneWidget);
      final movements = await movementRepository.listByLotId('lot-1');
      expect(movements.single.kind, LotMovementKind.arrival);
    });

    testWidgets('registra retorno no lote em operação', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.inOperation,
        ),
      );
      teamMemberRepository.insert(
        buildLotTeamMember(id: 'ltm-1', lotId: 'lot-1', name: 'João Souza'),
      );
      lotVehicleRepository.insert(
        buildLotVehicle(id: 'lv-1', lotId: 'lot-1', plate: 'ABC1D23'),
      );

      await pumpDetail(tester, 'lot-1');

      await tester.tap(find.text('Registrar retorno'));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('operational_lot_movement_confirm')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retorno registrada com sucesso.'), findsOneWidget);
      final movements = await movementRepository.listByLotId('lot-1');
      expect(movements.single.kind, LotMovementKind.returning);
    });

    testWidgets('hora inválida no diálogo não registra o movimento', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          status: OperationalLotStatus.inOperation,
        ),
      );
      lotVehicleRepository.insert(
        buildLotVehicle(id: 'lv-1', lotId: 'lot-1', plate: 'ABC1D23'),
      );

      await pumpDetail(tester, 'lot-1');

      await tester.tap(find.text('Registrar retorno'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('operational_lot_movement_time')),
        '25:99',
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('operational_lot_movement_confirm')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hora inválida. Use o formato HH:mm.'), findsOneWidget);
      expect(await movementRepository.listByLotId('lot-1'), isEmpty);
    });
  });

  group('CHECKPOINT INTERATIVO — responsividade', () {
    testWidgets('mobile empilha as seções sem overflow', (tester) async {
      final lotRepository = FakeOperationalLotRepository();
      lotRepository.insert(
        buildOperationalLot(id: 'lot-1', status: OperationalLotStatus.ready),
      );

      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => fixedNow,
        ),
        initialLocation: AppRoutes.operationsLotDetail('lot-1'),
        surfaceSize: const Size(420, 1800),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('PENDÊNCIAS'), findsOneWidget);
      expect(find.text('PROGRESSO'), findsOneWidget);

      final equipmentSection = find.byKey(
        const Key('operational_lot_section_equipment'),
      );
      await tester.scrollUntilVisible(equipmentSection, 400);
      expect(equipmentSection, findsOneWidget);
      expect(find.text('Registrar saída'), findsOneWidget);
    });
  });
}
