import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_model_context/play_model_context.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/models/assistant_read_filter.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

/// C5.11 — deterministic PLAY pipeline integration for Estoque/Equipamentos.
///
/// Uses an echo model port (no network, no credentials) and a synthetic module
/// query port with fictional allowlisted records. Covers the mandatory cases
/// A–R: maintenance, availability, specific item, ambiguity, quantity by
/// status, casual/module isolation, write non-execution, capability_missing,
/// query_error and operational continuity (C5.10-R3).
void main() {
  final caps = AssistantCapabilities.localPlayUi(
    demoFriendly: true,
  ).copyWith(canPlayModelContext: true);

  PlayLocalPipeline buildPipeline(
    _C511ModuleQueryPort modulePort,
    _EchoPort modelPort, {
    AssistantCapabilities? overrides,
  }) {
    return PlayLocalPipeline(
      capabilities: overrides ?? caps,
      moduleQueryPort: modulePort,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
      ),
      clock: () => DateTime(2026, 8, 23, 12),
    );
  }

  PlayModuleQuerySemanticState stateFor(
    PlayPipelineResult result,
    PlayModule module,
  ) {
    for (final state in result.modelSelection?.moduleStates ?? const []) {
      if (state.module == module) return state.state;
    }
    throw StateError('módulo $module sem estado semântico no resultado');
  }

  group('C5.11 manutenção', () {
    test('A. "Tem algum equipamento em manutenção?" consulta somente Estoque '
        'com filtro de status maintenance', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort(
        (request) =>
            'Consultei o estoque: encontrei os equipamentos em '
            'manutenção.',
      );
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process('Tem algum equipamento em manutenção?');

      expect(t.intentType, AssistantIntentType.equipmentRead);
      expect(modulePort.requests, hasLength(1));
      expect(modulePort.requests.single.module, PlayModule.equipment);
      expect(
        modulePort.requests.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'eq',
            value: 'maintenance',
          ),
        ),
      );
      expect(
        stateFor(t, PlayModule.equipment),
        PlayModuleQuerySemanticState.queriedFound,
      );
      expect(t.operationalMemory!.currentModule, 'Estoque');
      expect(t.operationalMemory!.lastQueryResultKind, 'found');
      expect(t.altersErp, isFalse);
    });

    test('B. "Quais equipamentos estão em manutenção?" lista os itens do '
        'estoque', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort(
        (request) => 'Encontrei 2 equipamentos em manutenção.',
      );
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process(
        'Quais equipamentos estão em manutenção?',
      );

      expect(t.intentType, AssistantIntentType.equipmentRead);
      expect(modulePort.requests, hasLength(1));
      expect(modulePort.requests.single.module, PlayModule.equipment);
      expect(
        modulePort.requests.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'eq',
            value: 'maintenance',
          ),
        ),
      );
      expect(
        stateFor(t, PlayModule.equipment),
        PlayModuleQuerySemanticState.queriedFound,
      );
      expect(t.modelSelection!.entries, hasLength(2));
      expect(t.modelSelection!.entries.first.displayName, 'Mesa Digital Demo');
    });

    test(
      'C. nenhum equipamento em manutenção → queriedEmpty honesto',
      () async {
        final modulePort = _C511ModuleQueryPort()
          ..equipmentKind = PlayModuleQueryResultKind.notFound;
        final modelPort = _EchoPort(
          (request) =>
              'Consultei o estoque e não encontrei equipamentos em '
              'manutenção no momento.',
        );
        final pipeline = buildPipeline(modulePort, modelPort);

        final t = await pipeline.process(
          'Tem algum equipamento em manutenção?',
        );

        expect(
          stateFor(t, PlayModule.equipment),
          PlayModuleQuerySemanticState.queriedEmpty,
        );
        expect(t.operationalMemory!.lastQueryResultKind, 'empty');
        expect(t.modelSelection!.emptyResults, contains('equipment'));
        // O payload entregue ao modelo declara a consulta executada com 0
        // registros — nunca "sem acesso".
        final payload = modelPort.requests.single.lastUserText;
        expect(payload, contains('status: queried'));
        expect(payload, contains('registros: 0'));
        expect(payload, isNot(contains('capability_missing')));
      },
    );

    test(
      'H. "Quantos equipamentos estão em manutenção?" mantém contagem real',
      () async {
        final modulePort = _C511ModuleQueryPort();
        final modelPort = _EchoPort(
          (request) => 'Há 2 equipamentos em manutenção.',
        );
        final pipeline = buildPipeline(modulePort, modelPort);

        final t = await pipeline.process(
          'Quantos equipamentos estão em manutenção?',
        );

        expect(t.intentType, AssistantIntentType.equipmentRead);
        expect(
          modulePort.requests.single.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'maintenance',
            ),
          ),
        );
        final state = t.modelSelection!.moduleStates.firstWhere(
          (s) => s.module == PlayModule.equipment,
        );
        expect(state.state, PlayModuleQuerySemanticState.queriedFound);
        expect(state.records, 2);
        expect(
          modelPort.requests.single.lastUserText,
          contains('registros: 2'),
        );
      },
    );
  });

  group('C5.11 disponibilidade', () {
    test('D. equipamento disponível → filtro status available', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort(
        (request) => 'Encontrei equipamentos disponíveis.',
      );
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process('Quais equipamentos estão disponíveis?');

      expect(t.intentType, AssistantIntentType.equipmentRead);
      expect(
        modulePort.requests.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'eq',
            value: 'available',
          ),
        ),
      );
      expect(
        stateFor(t, PlayModule.equipment),
        PlayModuleQuerySemanticState.queriedFound,
      );
    });

    test('E. equipamento indisponível → filtro de não disponíveis '
        '(reserved,maintenance,inactive)', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort(
        (request) => 'Encontrei os equipamentos indisponíveis.',
      );
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process(
        'Quais equipamentos estão indisponíveis?',
      );

      expect(
        modulePort.requests.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'status',
            operator: 'in',
            value: 'reserved,maintenance,inactive',
          ),
        ),
      );
      expect(
        stateFor(t, PlayModule.equipment),
        PlayModuleQuerySemanticState.queriedFound,
      );
    });

    test('F. equipamento específico "O QSC 12.2 está disponível?" → termo de '
        'busca name contains', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort((request) => 'O QSC 12.2 está disponível.');
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process('O QSC 12.2 está disponível?');

      expect(t.intentType, AssistantIntentType.equipmentRead);
      expect(
        modulePort.requests.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'name',
            operator: 'contains',
            value: 'qsc 12.2',
          ),
        ),
      );
      expect(
        stateFor(t, PlayModule.equipment),
        PlayModuleQuerySemanticState.queriedFound,
      );
      expect(t.modelSelection!.entries.single.displayName, 'QSC 12.2');
    });

    test('G. múltiplos equipamentos com o mesmo termo → ambiguidade sem '
        'escolha arbitrária', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort(
        (request) =>
            'Encontrei mais de um equipamento compatível com "QSC". '
            'Qual deles você quer verificar?',
      );
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process('O QSC está disponível?');

      expect(t.intentType, AssistantIntentType.equipmentRead);
      expect(
        modulePort.requests.single.filters,
        contains(
          const AssistantReadFilter(
            field: 'name',
            operator: 'contains',
            value: 'qsc',
          ),
        ),
      );
      // Ambos os registros compatíveis chegam ao modelo — o pipeline não
      // escolhe um arbitrariamente.
      expect(t.modelSelection!.entries, hasLength(2));
      final names = t.modelSelection!.entries.map((e) => e.displayName).toSet();
      expect(names, containsAll(['QSC 12.2', 'QSC 18']));
    });
  });

  group('C5.11 isolamento de módulos', () {
    test('I. pergunta casual "Bom dia." não consulta Estoque', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort((request) => 'Bom dia! Como posso ajudar?');
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process('Bom dia.');

      expect(modulePort.requests, isEmpty);
      expect(t.operationalMemory!.currentModule, isNull);
      expect(t.modelReplyUsed, isTrue);
      expect(
        modelPort.requests.single.lastUserText,
        contains('nenhuma consulta foi executada'),
      );
    });

    test(
      'J. pergunta de Agenda "Tenho evento amanhã?" não consulta Estoque',
      () async {
        final modulePort = _C511ModuleQueryPort();
        final modelPort = _EchoPort(
          (request) => 'Consultei sua agenda para amanhã.',
        );
        final pipeline = buildPipeline(modulePort, modelPort);

        await pipeline.process('Tenho evento amanhã?');

        // A pergunta de agenda planeja agenda (+ orçamento derivado do
        // evento) — jamais Estoque.
        expect(modulePort.requests, isNotEmpty);
        expect(
          modulePort.requests.where((r) => r.module == PlayModule.agenda),
          isNotEmpty,
          reason: 'pergunta de agenda consulta a agenda',
        );
        expect(
          modulePort.requests.where((r) => r.module == PlayModule.equipment),
          isEmpty,
          reason: 'pergunta de agenda nunca consulta o estoque',
        );
      },
    );

    test('K. escrita "Coloca o QSC em manutenção." não executa, não finge e '
        'não chama o modelo', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort(
        (request) => 'Resposta que nunca deve ser usada.',
      );
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process('Coloca o QSC em manutenção.');

      expect(modulePort.requests, isEmpty);
      expect(
        modelPort.requests,
        isEmpty,
        reason: 'escrita explícita não gera ida ao modelo',
      );
      expect(t.altersErp, isFalse);
      expect(t.executes, isFalse);
      expect(t.replyText, contains('ainda não está disponível'));
      expect(t.replyText, isNot(contains('concluído com sucesso')));
    });
  });

  group('C5.11 estados semânticos', () {
    test(
      'L. capability_missing: capability desabilitada não fabrica consulta',
      () async {
        final modulePort = _C511ModuleQueryPort();
        final modelPort = _EchoPort(
          (request) => 'Esse módulo ainda não está integrado ao assistente.',
        );
        final capsDisabled = caps.copyWith(
          canExecuteStructuredEquipmentRead: false,
        );
        final pipeline = buildPipeline(
          modulePort,
          modelPort,
          overrides: capsDisabled,
        );

        final t = await pipeline.process(
          'Tem algum equipamento em manutenção?',
        );

        expect(
          modulePort.requests,
          isEmpty,
          reason: 'capability ausente → nenhuma consulta executada',
        );
        expect(t.queryPlannerExecution!.executed, isFalse);
        expect(
          t.queryPlannerExecution!.plan.disabledCapabilities,
          contains('structuredEquipmentRead'),
        );
        expect(
          t.queryPlannerExecution!.plan.candidateModules,
          contains(PlayModule.equipment.name),
        );
        expect(t.altersErp, isFalse);
        expect(t.replyText, isNotEmpty);
      },
    );

    test(
      'L2. capability_disabled retornada pelo port → estado capability_missing',
      () async {
        final modulePort = _C511ModuleQueryPort()
          ..equipmentKind = PlayModuleQueryResultKind.capabilityDisabled;
        final modelPort = _EchoPort(
          (request) => 'Esse módulo ainda não está integrado.',
        );
        final pipeline = buildPipeline(modulePort, modelPort);

        final t = await pipeline.process(
          'Tem algum equipamento em manutenção?',
        );

        expect(
          stateFor(t, PlayModule.equipment),
          PlayModuleQuerySemanticState.capabilityMissing,
        );
        final payload = modelPort.requests.single.lastUserText;
        expect(payload, contains('status: capability_missing'));
        expect(payload, isNot(contains('registros:')));
      },
    );

    test(
      'M. query_error: erro de consulta vira estado error genérico',
      () async {
        final modulePort = _C511ModuleQueryPort()
          ..equipmentKind = PlayModuleQueryResultKind.internalFallback;
        final modelPort = _EchoPort(
          (request) => 'Não foi possível concluir a consulta neste momento.',
        );
        final pipeline = buildPipeline(modulePort, modelPort);

        final t = await pipeline.process(
          'Tem algum equipamento em manutenção?',
        );

        expect(
          stateFor(t, PlayModule.equipment),
          PlayModuleQuerySemanticState.queryError,
        );
        final payload = modelPort.requests.single.lastUserText;
        expect(payload, contains('status: error'));
        // Nenhum detalhe técnico/stack trace vaza para o modelo.
        expect(payload.toLowerCase(), isNot(contains('exception')));
        expect(payload.toLowerCase(), isNot(contains('stack')));
        expect(t.replyText, isNotEmpty);
      },
    );
  });

  group('C5.11 continuidade operacional (C5.10-R3)', () {
    test(
      'N. "E quais?" mantém o módulo Estoque e a intenção de manutenção',
      () async {
        final modulePort = _C511ModuleQueryPort();
        final modelPort = _EchoPort((request) => 'Consultei o estoque.');
        final pipeline = buildPipeline(modulePort, modelPort);

        final t1 = await pipeline.process(
          'Tem algum equipamento em manutenção?',
        );
        expect(t1.operationalMemory!.currentModule, 'Estoque');

        final t2 = await pipeline.process('E quais?');

        expect(t2.operationalMemory!.currentModule, 'Estoque');
        expect(modulePort.requests, hasLength(2));
        expect(modulePort.requests.last.module, PlayModule.equipment);
        expect(
          modulePort.requests.last.filters,
          contains(
            const AssistantReadFilter(
              field: 'status',
              operator: 'eq',
              value: 'maintenance',
            ),
          ),
        );
        expect(
          modelPort.requests.last.lastUserText,
          contains(
            'Pergunta do usuário: Quais equipamentos estão em manutenção?',
          ),
        );
      },
    );

    test('O. "E o 12.2?" aplica a entidade ao mesmo módulo Estoque', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort((request) => 'O 12.2 está disponível.');
      final pipeline = buildPipeline(modulePort, modelPort);

      final t1 = await pipeline.process('O QSC está disponível?');
      expect(t1.operationalMemory!.currentModule, 'Estoque');

      final t2 = await pipeline.process('E o 12.2?');

      expect(t2.operationalMemory!.currentModule, 'Estoque');
      expect(modulePort.requests, hasLength(2));
      expect(modulePort.requests.last.module, PlayModule.equipment);
      expect(
        modulePort.requests.last.filters,
        contains(
          const AssistantReadFilter(
            field: 'name',
            operator: 'contains',
            value: '12.2',
          ),
        ),
      );
      expect(t2.modelSelection!.entries.single.displayName, 'QSC 12.2');
    });

    test('P. "autorizado" sem pendência não executa nenhuma ação', () async {
      final modulePort = _C511ModuleQueryPort();
      final modelPort = _EchoPort(
        (request) => 'Não há nada pendente de autorização.',
      );
      final pipeline = buildPipeline(modulePort, modelPort);

      final t = await pipeline.process('autorizado');

      expect(
        modulePort.requests,
        isEmpty,
        reason: '"autorizado" sem pendência não consulta nenhum módulo',
      );
      expect(t.altersErp, isFalse);
      expect(t.executes, isFalse);
      expect(t.operationalMemory!.pendingAuthorization, isFalse);
    });

    test('Q. Agenda → Estoque → "autorizado": não recupera a Agenda', () async {
      final modulePort = _C511ModuleQueryPort();
      var equipmentCalls = 0;
      final modelPort = _EchoPort((request) {
        final text = request.lastUserText;
        if (text.contains('algum equipamento em manutenção')) {
          equipmentCalls++;
          if (equipmentCalls == 1) {
            return 'Para verificar isso eu precisaria consultar o módulo de '
                'equipamentos do OPPER PRO. Deseja que eu faça essa verificação?';
          }
        }
        return 'Consultei o estoque: encontrei os equipamentos em manutenção.';
      });
      final pipeline = buildPipeline(modulePort, modelPort);

      final t1 = await pipeline.process('Tenho evento amanhã?');
      expect(t1.operationalMemory!.currentModule, 'Agenda');

      final t2 = await pipeline.process('algum equipamento em manutenção');
      expect(t2.operationalMemory!.pendingAuthorization, isTrue);
      expect(t2.operationalMemory!.pendingModule, 'Estoque');
      expect(
        t2.operationalMemory!.pendingQuestion,
        'algum equipamento em manutenção',
      );

      final t3 = await pipeline.process('autorizado');

      // A autorização reexecuta a pendência do último turno relevante
      // (Estoque) — nunca a Agenda.
      expect(modulePort.requests.last.module, PlayModule.equipment);
      final payload = modelPort.requests.last.lastUserText;
      expect(payload, contains('algum equipamento em manutenção'));
      expect(payload.toLowerCase(), isNot(contains('agenda')));
      expect(payload.toLowerCase(), isNot(contains('evento amanhã')));
      expect(t3.operationalMemory!.pendingAuthorization, isFalse);
    });

    test(
      'R. Cliente → Estoque → "autorizado": não recupera o Cliente',
      () async {
        final modulePort = _C511ModuleQueryPort();
        var equipmentCalls = 0;
        final modelPort = _EchoPort((request) {
          final text = request.lastUserText;
          if (text.contains('algum equipamento em manutenção')) {
            equipmentCalls++;
            if (equipmentCalls == 1) {
              return 'Para verificar isso eu precisaria consultar o módulo de '
                  'equipamentos. Posso verificar isso?';
            }
          }
          return 'Consultei o estoque: encontrei os equipamentos em manutenção.';
        });
        final pipeline = buildPipeline(modulePort, modelPort);

        final t1 = await pipeline.process(
          'verifique se meu evento tem o cliente Ana',
        );
        expect(t1.operationalMemory!.currentModule, 'Clientes');

        final t2 = await pipeline.process('algum equipamento em manutenção');
        expect(t2.operationalMemory!.pendingAuthorization, isTrue);
        expect(t2.operationalMemory!.pendingModule, 'Estoque');

        final t3 = await pipeline.process('autorizado');

        expect(modulePort.requests.last.module, PlayModule.equipment);
        final payload = modelPort.requests.last.lastUserText;
        expect(payload, contains('algum equipamento em manutenção'));
        expect(payload, isNot(contains('Ana Souza')));
        expect(payload.toLowerCase(), isNot(contains('cliente')));
        expect(t3.operationalMemory!.pendingAuthorization, isFalse);
      },
    );
  });
}

/// Echo provider — returns deterministic content without network/credentials
/// and records every request.
class _EchoPort implements AssistantModelProviderPort {
  _EchoPort(this._contentFor);

  final String Function(AssistantModelRequest request) _contentFor;
  final List<AssistantModelRequest> requests = [];

  @override
  Future<AssistantModelResponse> complete(AssistantModelRequest request) async {
    requests.add(request);
    return AssistantModelResponse(
      id: 'echo-${requests.length}',
      providerId: 'echo',
      modelId: 'echo-model',
      content: _contentFor(request),
      createdAt: DateTime.utc(2026, 8, 23, 12),
    );
  }

  @override
  Stream<AssistantModelResponse> stream(AssistantModelRequest request) async* {
    yield await complete(request);
  }

  @override
  Future<int> countTokens(AssistantModelRequest request) async =>
      request.lastUserText.length;

  @override
  bool supportsVision() => false;

  @override
  bool supportsAudio() => false;

  @override
  bool supportsTools() => false;

  @override
  bool supportsJson() => false;

  @override
  Future<AssistantModelProviderHealth> health() async =>
      AssistantModelProviderHealth(
        status: AssistantModelProviderHealthStatus.healthy,
        checkedAt: DateTime.utc(2026, 8, 23, 12),
      );
}

/// Synthetic read port with fictional allowlisted equipment records. Mirrors
/// the real Estoque statuses: available / maintenance / inactive.
class _C511ModuleQueryPort implements PlayModuleQueryPort {
  final List<PlayModuleQueryRequest> requests = [];

  /// Default result kind for equipment queries (found unless overridden).
  PlayModuleQueryResultKind equipmentKind = PlayModuleQueryResultKind.found;

  static const _records = [
    PlayModuleQueryRecord(
      displayName: 'Caixa Ativa Demo',
      attributes: {
        'name': 'Caixa Ativa Demo',
        'status': 'available',
        'totalQuantity': '4',
        'inMaintenance': 'false',
        'level': 'fullyAvailable',
        'availableQuantity': '4',
      },
    ),
    PlayModuleQueryRecord(
      displayName: 'Mesa Digital Demo',
      attributes: {
        'name': 'Mesa Digital Demo',
        'status': 'maintenance',
        'totalQuantity': '1',
        'inMaintenance': 'true',
      },
    ),
    PlayModuleQueryRecord(
      displayName: 'Subwoofer Demo',
      attributes: {
        'name': 'Subwoofer Demo',
        'status': 'maintenance',
        'totalQuantity': '2',
        'inMaintenance': 'true',
      },
    ),
    PlayModuleQueryRecord(
      displayName: 'QSC 12.2',
      attributes: {
        'name': 'QSC 12.2',
        'status': 'available',
        'totalQuantity': '2',
        'inMaintenance': 'false',
      },
    ),
    PlayModuleQueryRecord(
      displayName: 'QSC 18',
      attributes: {
        'name': 'QSC 18',
        'status': 'reserved',
        'totalQuantity': '1',
        'inMaintenance': 'false',
      },
    ),
  ];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    switch (request.module) {
      case PlayModule.equipment:
        if (equipmentKind != PlayModuleQueryResultKind.found) {
          return PlayModuleQueryResult(
            module: PlayModule.equipment,
            kind: equipmentKind,
          );
        }
        final status = _filterValue(request, 'status', 'eq');
        final statuses = _filterValue(request, 'status', 'in');
        final name = _filterValue(request, 'name', 'contains');
        var records = _records;
        if (status != null) {
          records = records
              .where((r) => r.attributes['status'] == status)
              .toList();
        }
        if (statuses != null) {
          final allowed = statuses.split(',');
          records = records
              .where((r) => allowed.contains(r.attributes['status']))
              .toList();
        }
        if (name != null && name.isNotEmpty) {
          records = records
              .where(
                (r) =>
                    (r.attributes['name'] ?? '').toLowerCase().contains(name),
              )
              .toList();
        }
        if (records.isEmpty) {
          return PlayModuleQueryResult(
            module: PlayModule.equipment,
            kind: PlayModuleQueryResultKind.notFound,
          );
        }
        return PlayModuleQueryResult(
          module: PlayModule.equipment,
          kind: PlayModuleQueryResultKind.found,
          records: records,
          totalMatched: records.length,
        );
      case PlayModule.agenda:
        return PlayModuleQueryResult(
          module: PlayModule.agenda,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'Festa Sintética Alfa',
              attributes: {'title': 'Festa Sintética Alfa'},
            ),
          ],
        );
      case PlayModule.client:
        return PlayModuleQueryResult(
          module: PlayModule.client,
          kind: PlayModuleQueryResultKind.found,
          records: const [
            PlayModuleQueryRecord(
              displayName: 'Ana Souza',
              attributes: {'name': 'Ana Souza'},
            ),
          ],
        );
      default:
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.notFound,
        );
    }
  }

  static String? _filterValue(
    PlayModuleQueryRequest request,
    String field,
    String operator,
  ) {
    for (final filter in request.filters) {
      if (filter.field == field && filter.operator == operator) {
        return filter.value;
      }
    }
    return null;
  }
}
