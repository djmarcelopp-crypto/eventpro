import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/domain/play_query_planner/play_query_planner.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/models/assistant_read_pagination.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/models/assistant_read_sort.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';

PlayQueryPlannerInput input({
  required String text,
  String intent = 'unknown',
  Map<String, Object?> fields = const {},
  PlayDateResolution? dateResolution,
  AssistantCapabilities capabilities = const AssistantCapabilities(),
}) {
  return PlayQueryPlannerInput(
    sourceText: text,
    intentTypeName: intent,
    fields: fields,
    dateResolution: dateResolution,
    capabilities: capabilities,
  );
}

void main() {
  final planner = const PlayQueryPlanner();
  final caps = AssistantCapabilities.localPlayUi();

  group('C3 PlayQueryPlanner', () {
    test('1. pergunta sem data planeja módulo sem janela', () {
      final plan = planner.plan(
        input(
          text: 'Quem são meus clientes?',
          intent: 'searchClient',
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps, hasLength(1));
      expect(plan.steps.single.module, PlayModule.client);
      expect(plan.dateFrom, isNull);
      expect(plan.dateTo, isNull);
      expect(plan.steps.single.windowFrom, isNull);
    });

    test('2. data única é preservada na janela do passo', () {
      final plan = planner.plan(
        input(
          text: 'Como está minha agenda amanhã?',
          intent: 'checkSchedule',
          dateResolution: PlayDateResolution.single(
            DateTime(2026, 7, 24),
            originalPhrase: 'amanhã',
          ),
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.single.module, PlayModule.agenda);
      expect(plan.dateFrom, DateTime(2026, 7, 24));
      expect(plan.dateTo, DateTime(2026, 7, 24));
      expect(plan.steps.single.windowFrom, DateTime(2026, 7, 24));
      expect(plan.steps.single.windowTo, DateTime(2026, 7, 24));
    });

    test('3. janela de datas é propagada aos passos', () {
      final plan = planner.plan(
        input(
          text: 'Quais orçamentos tenho na próxima semana?',
          intent: 'readQuote',
          dateResolution: PlayDateResolution.window(
            from: DateTime(2026, 7, 27),
            to: DateTime(2026, 8, 2),
            label: 'próxima semana',
          ),
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.dateFrom, DateTime(2026, 7, 27));
      expect(plan.dateTo, DateTime(2026, 8, 2));
      expect(plan.steps.single.windowFrom, DateTime(2026, 7, 27));
      expect(plan.steps.single.windowTo, DateTime(2026, 8, 2));
      expect(plan.dateLabel, 'próxima semana');
    });

    test('4. pergunta específica de Agenda planeja apenas agenda', () {
      final plan = planner.plan(
        input(
          text: 'Quais são meus compromissos de amanhã?',
          dateResolution: PlayDateResolution.single(DateTime(2026, 7, 24)),
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.map((s) => s.module), [PlayModule.agenda]);
      expect(plan.steps.single.sorting, isNotEmpty);
      expect(
        plan.steps.single.sorting.first,
        const AssistantReadSort(field: 'start', ascending: true),
      );
    });

    test('5. pergunta específica de Cliente preserva filtro por nome', () {
      final plan = planner.plan(
        input(
          text: 'Me mostre o cliente João',
          intent: 'searchClient',
          fields: const {'client': 'João'},
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.single.module, PlayModule.client);
      expect(
        plan.steps.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'name',
            operator: 'contains',
            value: 'João',
          ),
        ),
      );
    });

    test('6. pergunta específica de Orçamento planeja apenas quotes', () {
      final plan = planner.plan(
        input(
          text: 'Quais orçamentos tenho para setembro?',
          dateResolution: PlayDateResolution.window(
            from: DateTime(2026, 9, 1),
            to: DateTime(2026, 9, 30),
            label: 'setembro',
          ),
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.map((s) => s.module), [PlayModule.quote]);
      expect(plan.steps.single.windowFrom, DateTime(2026, 9, 1));
      expect(plan.steps.single.windowTo, DateTime(2026, 9, 30));
      expect(plan.steps.single.sorting.first.field, 'createdAt');
    });

    test('7. pergunta multi-módulo planeja agenda + orçamentos', () {
      final plan = planner.plan(
        input(
          text: 'Como está meu evento de sábado?',
          dateResolution: PlayDateResolution.single(
            DateTime(2026, 8, 29),
            originalPhrase: 'sábado',
          ),
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.map((s) => s.module), [
        PlayModule.agenda,
        PlayModule.quote,
      ]);
      expect(plan.candidateModules, containsAll(['agenda', 'quote']));
      // Quote step depends on agenda in the "evento" correlation case.
      expect(plan.steps.last.dependsOn, [PlayModule.agenda]);
      // Both steps share the C1 window.
      for (final step in plan.steps) {
        expect(step.windowFrom, DateTime(2026, 8, 29));
        expect(step.windowTo, DateTime(2026, 8, 29));
      }
    });

    test('8. intenção ambígua retorna needsClarification sem inventar', () {
      final plan = planner.plan(
        input(text: 'Como está meu evento?', capabilities: caps),
      );

      expect(plan.kind, PlayQueryPlannerKind.needsClarification);
      expect(plan.steps, isEmpty);
      expect(plan.clarificationReason, isNotNull);
      expect(plan.reason, contains('esclarecimento'));
    });

    test('9. capability desabilitada não consulta e registra indisponível', () {
      final restricted = caps.copyWith(canExecuteStructuredQuoteRead: false);
      final plan = planner.plan(
        input(
          text: 'Quais orçamentos tenho para setembro?',
          dateResolution: PlayDateResolution.window(
            from: DateTime(2026, 9, 1),
            to: DateTime(2026, 9, 30),
          ),
          capabilities: restricted,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.unsupported);
      expect(plan.steps, isEmpty);
      expect(
        plan.disabledCapabilities,
        contains(AssistantReadCapabilities.structuredQuoteRead),
      );
      expect(plan.reason, contains('capability desabilitada'));
    });

    test('10. planner é exclusivamente read-only', () {
      final plan = planner.plan(
        input(
          text: 'Como está meu evento de sábado?',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
      );
      final writeIntent = planner.plan(
        input(
          text: 'Quero criar um evento no sábado',
          intent: 'createEvent',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
      );

      expect(plan.isReadOnly, isTrue);
      expect(plan.toDeterministicMap()['altersErp'], isFalse);
      expect(plan.toDeterministicMap()['executesActions'], isFalse);
      expect(writeIntent.kind, PlayQueryPlannerKind.unsupported);
      expect(writeIntent.steps, isEmpty);
    });

    test('11. plano é determinístico — mesma entrada gera mesmo plano', () {
      final a = planner.plan(
        input(
          text: 'Como está meu evento de sábado?',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
      );
      final b = planner.plan(
        input(
          text: 'Como está meu evento de sábado?',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
      );

      expect(a.id, b.id);
      expect(a.toDeterministicMap(), b.toDeterministicMap());
      expect(a.steps.first.priority, b.steps.first.priority);
    });

    test('12. filtros são preservados no plano', () {
      final plan = planner.plan(
        input(
          text: 'Me mostre o cliente João Pereira',
          intent: 'searchClient',
          fields: const {'client': 'João Pereira'},
          capabilities: caps,
        ),
      );

      final filters = plan.steps.single.filters;
      expect(filters, hasLength(1));
      expect(filters.single.field, 'name');
      expect(filters.single.operator, 'contains');
      expect(filters.single.value, 'João Pereira');
    });

    test('13. dateFrom/dateTo do C1 são preservados no plano', () {
      final plan = planner.plan(
        input(
          text: 'Quais orçamentos tenho na próxima semana?',
          fields: const {'dateFrom': '2026-07-27', 'dateTo': '2026-08-02'},
          capabilities: caps,
        ),
      );

      expect(plan.dateFrom, DateTime(2026, 7, 27));
      expect(plan.dateTo, DateTime(2026, 8, 2));
      expect(plan.steps.single.windowFrom, DateTime(2026, 7, 27));
      expect(plan.steps.single.windowTo, DateTime(2026, 8, 2));
    });

    test('14. paginação e ordenação são declaradas no plano', () {
      final plan = planner.plan(
        input(
          text: 'Quais orçamentos tenho para setembro?',
          dateResolution: PlayDateResolution.window(
            from: DateTime(2026, 9, 1),
            to: DateTime(2026, 9, 30),
          ),
          capabilities: caps,
        ),
      );

      final step = plan.steps.single;
      expect(step.pagination.isValid, isTrue);
      expect(step.pagination.limit, AssistantReadPagination.defaultLimit);
      expect(step.sorting, isNotEmpty);
      expect(
        step.sorting.first,
        const AssistantReadSort(field: 'createdAt', ascending: false),
      );
    });

    test('15. múltiplas consultas quando realmente necessárias', () {
      final plan = planner.plan(
        input(
          text: 'Como está meu evento de sábado?',
          dateResolution: PlayDateResolution.single(DateTime(2026, 8, 29)),
          capabilities: caps,
        ),
      );

      expect(plan.steps.length, 2);
      // Deterministic execution order by priority: agenda first, quote second.
      expect(plan.steps[0].priority, lessThan(plan.steps[1].priority));
      expect(plan.steps.map((s) => s.module.name), ['agenda', 'quote']);
    });

    test('16. C5.9 leitura de orçamento planeja passo quote (pendente)', () {
      final plan = planner.plan(
        input(
          text: 'Tenho algum orçamento pendente?',
          intent: 'quoteStatusRead',
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.map((s) => s.module), [PlayModule.quote]);
      expect(
        plan.steps.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'in',
            value: 'draft,sent',
          ),
        ),
      );
    });

    test('17. C5.9 leitura de orçamento aprovado filtra por status eq', () {
      final plan = planner.plan(
        input(
          text: 'Qual orçamento está aprovado?',
          intent: 'quoteStatusRead',
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.query);
      expect(plan.steps.single.module, PlayModule.quote);
      expect(
        plan.steps.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'eq',
            value: 'approved',
          ),
        ),
      );
    });

    test('18. C5.9 escrita de orçamento continua rejeitada no planner', () {
      final plan = planner.plan(
        input(
          text: 'Crie um orçamento.',
          intent: 'createQuote',
          capabilities: caps,
        ),
      );

      expect(plan.kind, PlayQueryPlannerKind.unsupported);
      expect(plan.steps, isEmpty);
    });

    test(
      '19. C5.9 "próximo evento" com janela aberta planeja agenda+quote',
      () {
        final plan = planner.plan(
          input(
            text: 'Qual é meu próximo evento?',
            dateResolution: PlayDateResolution.openWindow(
              DateTime(2026, 8, 23),
              label: 'próximo evento',
            ),
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps.map((s) => s.module.name), ['agenda', 'quote']);
        expect(plan.steps.first.windowFrom, DateTime(2026, 8, 23));
        expect(plan.steps.first.windowTo, isNull);
      },
    );

    group('C5.11 planejamento de Estoque/Equipamentos', () {
      test('20. manutenção agrega filtro status eq maintenance', () {
        final plan = planner.plan(
          input(
            text: 'Tem algum equipamento em manutenção?',
            intent: 'equipmentRead',
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps, hasLength(1));
        expect(plan.steps.single.module, PlayModule.equipment);
        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'maintenance',
            ),
          ),
        );
      });

      test('21. disponibilidade agrega filtro status eq available', () {
        final plan = planner.plan(
          input(
            text: 'Quais equipamentos estão disponíveis?',
            intent: 'equipmentRead',
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps.single.module, PlayModule.equipment);
        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'available',
            ),
          ),
        );
      });

      test(
        '22. indisponibilidade agrega status in reserved,maintenance,inactive',
        () {
          final plan = planner.plan(
            input(
              text: 'Quais equipamentos estão indisponíveis?',
              intent: 'equipmentRead',
              capabilities: caps,
            ),
          );

          expect(plan.kind, PlayQueryPlannerKind.query);
          expect(plan.steps.single.module, PlayModule.equipment);
          expect(
            plan.steps.single.filters,
            contains(
              const AssistantReadFilter(
                field: 'status',
                operator: 'in',
                value: 'reserved,maintenance,inactive',
              ),
            ),
          );
        },
      );

      test('23. item específico gera name contains sem status', () {
        final plan = planner.plan(
          input(
            text: 'O QSC 12.2 está disponível?',
            intent: 'equipmentRead',
            fields: const {'equipmentSearch': 'qsc 12.2'},
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps.single.module, PlayModule.equipment);
        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'name',
              operator: 'contains',
              value: 'qsc 12.2',
            ),
          ),
        );
        expect(
          plan.steps.single.filters.where((f) => f.field == 'status'),
          isEmpty,
          reason: 'item específico nunca filtra status (ambiguidade real)',
        );
      });

      test('24. pergunta de Agenda não planeja Estoque', () {
        final plan = planner.plan(
          input(
            text: 'Tenho evento amanhã?',
            intent: 'checkSchedule',
            capabilities: caps,
          ),
        );

        expect(
          plan.steps.map((s) => s.module),
          isNot(contains(PlayModule.equipment)),
        );
      });

      test('25. escrita não é planejada pelo planner (somente leitura)', () {
        final plan = planner.plan(
          input(
            text: 'Coloca o QSC em manutenção.',
            intent: 'createEvent',
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.unsupported);
        expect(plan.steps, isEmpty);
      });

      test(
        '26. capability desabilitada registra disabled sem fabricar passo',
        () {
          final disabledCaps = caps.copyWith(
            canExecuteStructuredEquipmentRead: false,
          );
          final plan = planner.plan(
            input(
              text: 'Tem algum equipamento em manutenção?',
              intent: 'equipmentRead',
              capabilities: disabledCaps,
            ),
          );

          expect(plan.kind, PlayQueryPlannerKind.unsupported);
          expect(plan.steps, isEmpty);
          expect(
            plan.disabledCapabilities,
            contains(AssistantReadCapabilities.structuredEquipmentRead),
          );
          expect(plan.candidateModules, contains(PlayModule.equipment.name));
        },
      );
    });

    group('CP-4 planejamento de Contratos (somente leitura)', () {
      test('27. pergunta sobre contratos planeja um único passo contract', () {
        final plan = planner.plan(
          input(
            text: 'Como estão meus contratos?',
            intent: 'contractRead',
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps, hasLength(1));
        expect(plan.steps.single.module, PlayModule.contract);
        expect(
          plan.steps.single.sorting,
          contains(
            const AssistantReadSort(field: 'createdAt', ascending: false),
          ),
        );
      });

      test('28. "assinados" agrega filtro status eq signed', () {
        final plan = planner.plan(
          input(
            text: 'Quais contratos estão assinados?',
            intent: 'contractRead',
            capabilities: caps,
          ),
        );

        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'signed',
            ),
          ),
        );
      });

      test('29. "ativos" agrega status in generated,sent,signed', () {
        final plan = planner.plan(
          input(
            text: 'Tenho quantos contratos ativos?',
            intent: 'contractRead',
            capabilities: caps,
          ),
        );

        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'in',
              value: 'generated,sent,signed',
            ),
          ),
        );
      });

      test('30. o número CTR- sozinho já roteia para contratos', () {
        final plan = planner.plan(
          input(
            text: 'Me mostra o CTR-2026-0001',
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps.single.module, PlayModule.contract);
      });

      test('31. capability desabilitada não fabrica passo nem promete', () {
        final disabledCaps = caps.copyWith(
          canExecuteStructuredContractRead: false,
        );
        final plan = planner.plan(
          input(
            text: 'Como estão meus contratos?',
            intent: 'contractRead',
            capabilities: disabledCaps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.unsupported);
        expect(plan.steps, isEmpty);
        expect(
          plan.disabledCapabilities,
          contains(AssistantReadCapabilities.structuredContractRead),
        );
        expect(plan.candidateModules, contains(PlayModule.contract.name));
      });

      test('32. o plano de contrato é somente leitura', () {
        final plan = planner.plan(
          input(
            text: 'Como estão meus contratos?',
            intent: 'contractRead',
            capabilities: caps,
          ),
        );

        expect(plan.toDeterministicMap()['altersErp'], isFalse);
        expect(plan.toDeterministicMap()['executesActions'], isFalse);
      });
    });

    group('CP-5 planejamento de Operações e Logística (somente leitura)', () {
      test('33. pergunta sobre lotes planeja um passo operationalLot', () {
        final plan = planner.plan(
          input(
            text: 'Como estão meus lotes operacionais?',
            intent: 'operationalLotRead',
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps, hasLength(1));
        expect(plan.steps.single.module, PlayModule.operationalLot);
        expect(
          plan.steps.single.sorting,
          contains(
            const AssistantReadSort(field: 'createdAt', ascending: false),
          ),
        );
      });

      test('34. "em preparação" agrega filtro status eq preparing', () {
        final plan = planner.plan(
          input(
            text: 'Quais lotes estão em preparação?',
            intent: 'operationalLotRead',
            capabilities: caps,
          ),
        );

        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'preparing',
            ),
          ),
        );
      });

      test('35. "cancelados" agrega filtro terminal e não o genérico ativo', () {
        final plan = planner.plan(
          input(
            text: 'Me mostra os lotes cancelados',
            intent: 'operationalLotRead',
            capabilities: caps,
          ),
        );

        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'cancelled',
            ),
          ),
        );
      });

      test('36. o número LOT- sozinho já roteia para operações', () {
        final plan = planner.plan(
          input(text: 'Me mostra o LOT-2026-0001', capabilities: caps),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps.single.module, PlayModule.operationalLot);
      });

      test('37. pergunta sobre frota planeja um passo vehicle', () {
        final plan = planner.plan(
          input(
            text: 'Como está minha frota?',
            intent: 'vehicleRead',
            capabilities: caps,
          ),
        );

        expect(plan.kind, PlayQueryPlannerKind.query);
        expect(plan.steps, hasLength(1));
        expect(plan.steps.single.module, PlayModule.vehicle);
        expect(
          plan.steps.single.sorting,
          contains(const AssistantReadSort(field: 'plate', ascending: true)),
        );
      });

      test('38. "em manutenção" agrega filtro status eq maintenance', () {
        final plan = planner.plan(
          input(
            text: 'Quais veículos estão em manutenção?',
            intent: 'vehicleRead',
            capabilities: caps,
          ),
        );

        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'maintenance',
            ),
          ),
        );
      });

      test('39. "inativos" não é confundido com disponível', () {
        final plan = planner.plan(
          input(
            text: 'Quais veículos estão inativos?',
            intent: 'vehicleRead',
            capabilities: caps,
          ),
        );

        expect(
          plan.steps.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'inactive',
            ),
          ),
        );
      });

      test('40. "placa de som" não planeja passo de frota', () {
        final plan = planner.plan(
          input(text: 'Tem placa de som disponível?', capabilities: caps),
        );

        expect(
          plan.steps.map((s) => s.module),
          isNot(contains(PlayModule.vehicle)),
        );
      });

      test('41. capability desabilitada não fabrica passo nem promete', () {
        final disabledCaps = caps.copyWith(
          canExecuteStructuredOperationalLotRead: false,
          canExecuteStructuredVehicleRead: false,
        );
        final lots = planner.plan(
          input(
            text: 'Como estão meus lotes operacionais?',
            intent: 'operationalLotRead',
            capabilities: disabledCaps,
          ),
        );
        final fleet = planner.plan(
          input(
            text: 'Como está minha frota?',
            intent: 'vehicleRead',
            capabilities: disabledCaps,
          ),
        );

        expect(lots.kind, PlayQueryPlannerKind.unsupported);
        expect(lots.steps, isEmpty);
        expect(
          lots.disabledCapabilities,
          contains(AssistantReadCapabilities.structuredOperationalLotRead),
        );
        expect(
          lots.candidateModules,
          contains(PlayModule.operationalLot.name),
        );

        expect(fleet.kind, PlayQueryPlannerKind.unsupported);
        expect(fleet.steps, isEmpty);
        expect(
          fleet.disabledCapabilities,
          contains(AssistantReadCapabilities.structuredVehicleRead),
        );
        expect(fleet.candidateModules, contains(PlayModule.vehicle.name));
      });

      test('42. os planos de operações e logística são somente leitura', () {
        for (final plan in [
          planner.plan(
            input(
              text: 'Como estão meus lotes operacionais?',
              intent: 'operationalLotRead',
              capabilities: caps,
            ),
          ),
          planner.plan(
            input(
              text: 'Como está minha frota?',
              intent: 'vehicleRead',
              capabilities: caps,
            ),
          ),
        ]) {
          expect(plan.toDeterministicMap()['altersErp'], isFalse);
          expect(plan.toDeterministicMap()['executesActions'], isFalse);
        }
      });
    });

    group('CP-6 vocabulário de status consistente entre módulos', () {
      List<AssistantReadFilter> filtersFor(PlayModule module, String text) {
        final plan = planner.plan(input(text: text, capabilities: caps));
        final step = plan.steps.where((s) => s.module == module).firstOrNull;
        return step?.filters ?? const [];
      }

      test('43. "recusados"/"cancelados"/"rascunho" filtram orçamentos '
          'em vez de devolver a lista inteira', () {
        expect(
          filtersFor(PlayModule.quote, 'Quais orçamentos foram recusados?'),
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'rejected',
            ),
          ),
        );
        expect(
          filtersFor(PlayModule.quote, 'Me mostra os orçamentos cancelados'),
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'cancelled',
            ),
          ),
        );
        expect(
          filtersFor(PlayModule.quote, 'Orçamentos em rascunho'),
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'draft',
            ),
          ),
        );
      });

      test('44. "em aberto" usa o mesmo par do léxico (draft,sent)', () {
        expect(
          filtersFor(PlayModule.quote, 'Quantos orçamentos estão em aberto?'),
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'in',
              value: 'draft,sent',
            ),
          ),
        );
      });

      test('45. plural de disponibilidade não passa batido na frota', () {
        // "disponiveis" não contém "disponivel": sem o plural explícito o passo
        // saía sem filtro e a resposta trazia a frota inteira, manutenção junto.
        expect(
          filtersFor(PlayModule.vehicle, 'Quais veículos estão disponíveis?'),
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'available',
            ),
          ),
        );
        expect(
          filtersFor(PlayModule.vehicle, 'Quais veículos estão indisponíveis?'),
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'unavailable',
            ),
          ),
        );
      });

      test('46. "lotes inativos" não devolve os lotes ativos', () {
        final filters = filtersFor(
          PlayModule.operationalLot,
          'Quais lotes estão inativos?',
        );
        final active = filtersFor(
          PlayModule.operationalLot,
          'Quais lotes estão ativos?',
        );

        expect(
          filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'in',
              value: 'finalized,cancelled',
            ),
          ),
        );
        expect(filters, isNot(equals(active)));
        expect(
          active,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'in',
              value: 'planned,preparing,ready,inOperation,returning,review',
            ),
          ),
        );
      });

      test('47. um plano composto filtra cada módulo com o mesmo vocabulário',
          () {
        final plan = planner.plan(
          input(
            text: 'Quais contratos e orçamentos estão recusados?',
            capabilities: caps,
          ),
        );

        final quote = plan.steps
            .firstWhere((s) => s.module == PlayModule.quote)
            .filters;
        final contract = plan.steps
            .firstWhere((s) => s.module == PlayModule.contract)
            .filters;

        expect(
          quote,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'rejected',
            ),
          ),
        );
        // Contratos não têm status `rejected`; o passo de contrato permanece
        // sem filtro inventado em vez de receber um valor de outro domínio.
        expect(
          contract.where((f) => f.value.contains('rejected')),
          isEmpty,
        );
      });
    });
  });
}
