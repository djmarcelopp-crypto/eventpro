import 'package:eventpro/app/router/app_router.dart';
import 'package:eventpro/features/operations/models/operational_lot_status.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_operational_lot_repository.dart';
import 'operations_test_helpers.dart';
import 'operations_ui_helpers.dart';
import 'providers/operations_provider_overrides.dart';

void main() {
  group('AppRoutes (Lote Operacional)', () {
    test('expõe as rotas de lote operacional', () {
      expect(AppRoutes.operationsLots, '/operations/lots');
      expect(AppRoutes.operationsLotDetail('lot-1'), '/operations/lots/lot-1');
      expect(AppRoutes.operationsLotNew, '/operations/lots/new');
    });

    test('FASE 5: novo lote com quoteId informado', () {
      expect(
        AppRoutes.operationsLotNewWithQuote('quote-1'),
        '/operations/lots/new?quoteId=quote-1',
      );
    });
  });

  group('OperationalLotsScreen', () {
    late FakeOperationalLotRepository lotRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
    });

    testWidgets('exibe estado vazio premium', (tester) async {
      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => DateTime(2026, 8, 1, 12),
        ),
      );

      expect(find.text('OPERAÇÕES DOS EVENTOS'), findsOneWidget);
      expect(find.text('Nenhuma operação de evento criada.'), findsOneWidget);
      expect(find.text('+ NOVA OPERAÇÃO'), findsOneWidget);
    });

    testWidgets('exibe estado de erro', (tester) async {
      lotRepository.shouldFailOnNextListAll = true;
      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => DateTime(2026, 8, 1, 12),
        ),
      );

      expect(find.text('Algo deu errado'), findsOneWidget);
    });

    testWidgets('lista lotes carregados com número, evento e status', (
      tester,
    ) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          number: 'LOT-2026-0001',
          eventName: 'Casamento Ana & João',
          status: OperationalLotStatus.planned,
        ),
      );
      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => DateTime(2026, 8, 1, 12),
        ),
      );

      expect(find.text('LOT-2026-0001'), findsOneWidget);
      expect(find.text('Casamento Ana & João'), findsOneWidget);
      expect(find.text('PLANEJADO'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
    });

    testWidgets('título mostra o total de lotes', (tester) async {
      lotRepository.insert(buildOperationalLot(id: 'lot-1'));
      lotRepository.insert(
        buildOperationalLot(id: 'lot-2', number: 'LOT-2026-0002'),
      );
      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => DateTime(2026, 8, 1, 12),
        ),
      );

      expect(find.text('OPERAÇÕES DOS EVENTOS • 2'), findsOneWidget);
    });
  });

  group('OperationalLotDetailScreen', () {
    late FakeOperationalLotRepository lotRepository;

    setUp(() {
      lotRepository = FakeOperationalLotRepository();
    });

    testWidgets('lote inexistente exibe estado de erro', (tester) async {
      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => DateTime(2026, 8, 1, 12),
        ),
        initialLocation: AppRoutes.operationsLotDetail('missing'),
      );

      expect(find.text('Algo deu errado'), findsOneWidget);
    });

    testWidgets('exibe número, status e seções do lote', (tester) async {
      lotRepository.insert(
        buildOperationalLot(
          id: 'lot-1',
          number: 'LOT-2026-0001',
          status: OperationalLotStatus.ready,
        ),
      );
      await pumpOperationsApp(
        tester,
        overrides: operationsProviderOverrides(
          lotRepository: lotRepository,
          clock: () => DateTime(2026, 8, 1, 12),
        ),
        initialLocation: AppRoutes.operationsLotDetail('lot-1'),
      );

      expect(find.text('LOT-2026-0001'), findsOneWidget);
      expect(find.text('PRONTO'), findsOneWidget);
      expect(find.text('EQUIPAMENTOS'), findsOneWidget);
      expect(find.text('CONFERÊNCIA DE EQUIPAMENTOS'), findsOneWidget);
      expect(find.text('EQUIPE'), findsNWidgets(2));
      expect(find.text('VEÍCULOS'), findsNWidgets(2));
      expect(find.text('CHECKLIST OPERACIONAL'), findsOneWidget);
      expect(find.text('MOVIMENTAÇÃO'), findsOneWidget);
      expect(find.text('Nenhum equipamento previsto.'), findsOneWidget);
      expect(find.text('Nenhum colaborador previsto.'), findsOneWidget);
      expect(find.text('Nenhum veículo previsto.'), findsOneWidget);
      expect(find.text('Nenhum item de checklist.'), findsOneWidget);
      expect(find.text('Nenhum movimento registrado.'), findsOneWidget);
    });
  });
}
