import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_intent.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_planner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const planner = LocalAssistantReadPlanner();

  AssistantReadQuery plan(AssistantReadIntent intent) =>
      planner.plan(intent, requestId: 'req-1');

  group('CP-5 LocalAssistantReadPlanner — Operações e Logística', () {
    test('lotes sem status planejam leitura paginada do módulo operações', () {
      final query = plan(const ReadOperationalLotsIntent());

      expect(query.module, AssistantReadModules.operationalLot);
      expect(
        query.requiredCapabilities,
        contains(AssistantReadCapabilities.structuredOperationalLotRead),
      );
      expect(query.filters, isEmpty);
      expect(query.pagination.offset, 0);
    });

    test('status canônico do lote vira filtro eq sem passar pelo léxico', () {
      final query = plan(
        const ReadOperationalLotsIntent(statusName: 'inOperation'),
      );

      expect(
        query.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'eq',
            value: 'inOperation',
          ),
        ),
      );
    });

    test('lote por número usa eq quando o LOT- aparece', () {
      final exact = plan(const ReadOperationalLotByNumberIntent('LOT-2026-0001'));
      final loose = plan(const ReadOperationalLotByNumberIntent('0001'));

      expect(exact.filters.single.operator, 'eq');
      expect(exact.module, AssistantReadModules.operationalLot);
      expect(loose.filters.single.operator, 'contains');
    });

    test('frota planeja leitura do módulo logística', () {
      final query = plan(const ReadVehiclesIntent());

      expect(query.module, AssistantReadModules.vehicle);
      expect(
        query.requiredCapabilities,
        contains(AssistantReadCapabilities.structuredVehicleRead),
      );
      expect(query.filters, isEmpty);
    });

    test('status canônico do veículo vira filtro eq', () {
      final query = plan(const ReadVehiclesIntent(statusName: 'maintenance'));

      expect(
        query.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'eq',
            value: 'maintenance',
          ),
        ),
      );
    });

    test('veículo por placa usa contains sobre plate', () {
      final query = plan(const ReadVehicleByPlateIntent('ABC-1234'));

      expect(query.module, AssistantReadModules.vehicle);
      expect(query.sorting.single.field, 'plate');
      expect(
        query.filters,
        contains(
          const AssistantReadFilter(
            field: 'plate',
            operator: 'contains',
            value: 'ABC-1234',
          ),
        ),
      );
    });

    test('limite é limitado ao máximo da paginação', () {
      final query = plan(const ReadVehiclesIntent(limit: 999));

      expect(query.pagination.limit, AssistantReadPagination.maxLimit);
    });

    test('todas as consultas de CP-5 são somente leitura', () {
      for (final intent in const [
        ReadOperationalLotsIntent(),
        ReadOperationalLotByNumberIntent('LOT-2026-0001'),
        ReadVehiclesIntent(),
        ReadVehicleByPlateIntent('ABC-1234'),
      ]) {
        final query = plan(intent);
        expect(query.filters.every((f) => f.isValid), isTrue);
        expect(query.toDeterministicMap()['module'], query.module);
      }
    });
  });
}
