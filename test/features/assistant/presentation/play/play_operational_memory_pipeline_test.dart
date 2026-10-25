import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/model_provider/assistant_model.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_provider_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_play_model_orchestrator.dart';

/// C5.10 — deterministic PLAY pipeline integration for the operational
/// conversation memory. Uses an echo model port (no network, no credentials)
/// and a synthetic module query port with fictional records.
void main() {
  final caps = AssistantCapabilities.localPlayUi(
    demoFriendly: true,
  ).copyWith(canPlayModelContext: true);

  test('1 autorização: "autorizado" reexecuta a consulta pendente', () async {
    var calls = 0;
    final modelPort = _EchoPort((request) {
      calls++;
      if (calls == 1) {
        return 'Para verificar os equipamentos em manutenção, eu precisaria '
            'acessar o módulo de equipamentos do OPPER PRO. Se você me '
            'autorizar, posso buscar esses dados. Quer que eu faça essa '
            'consulta?';
      }
      return 'Consultei o módulo de equipamentos: ainda não há leitura '
          'automatizada habilitada para esse módulo no assistente.';
    });
    final modulePort = _SyntheticModuleQueryPort();
    final pipeline = PlayLocalPipeline(
      capabilities: caps,
      moduleQueryPort: modulePort,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
      ),
      clock: () => DateTime(2026, 8, 23, 12),
    );

    final t1 = await pipeline.process(
      'quais equipamentos estão em manutenção?',
    );
    expect(t1.operationalMemory, isNotNull);
    expect(t1.operationalMemory!.pendingAuthorization, isTrue);
    expect(t1.operationalMemory!.pendingModule, 'Estoque');
    expect(t1.operationalMemory!.pendingQuestion, contains('equipamentos'));

    final t2 = await pipeline.process('autorizado');
    expect(t2.modelReplyUsed, isTrue);
    expect(t2.operationalMemory!.pendingAuthorization, isFalse);
    // O modelo não recebeu "autorizado" como pergunta nova — recebeu a
    // consulta pendente reexecutada.
    expect(modelPort.requests.length, 2);
    expect(
      modelPort.requests.last.lastUserText,
      contains('Pergunta do usuário: quais equipamentos estão em manutenção?'),
    );
    expect(t2.replyText, isNotEmpty);
  });

  test('2 continuidade temporal: "e amanhã?" mantém o módulo Agenda', () async {
    final modelPort = _EchoPort(
      (request) => 'Consultei sua agenda. Aqui está o resumo.',
    );
    final modulePort = _SyntheticModuleQueryPort();
    final pipeline = PlayLocalPipeline(
      capabilities: caps,
      moduleQueryPort: modulePort,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
      ),
      clock: () => DateTime(2026, 8, 23, 12),
    );

    final t1 = await pipeline.process('Como está minha agenda esta semana?');
    expect(t1.operationalMemory!.currentModule, 'Agenda');
    expect(t1.operationalMemory!.lastQueryResultKind, 'found');

    final t2 = await pipeline.process('e amanhã?');
    expect(t2.operationalMemory!.currentModule, 'Agenda');
    // O texto efetivo foi reescrito e replanejado para a nova janela.
    expect(
      modelPort.requests.last.lastUserText,
      contains('Pergunta do usuário: Como está minha agenda amanhã?'),
    );
    expect(t2.queryPlannerExecution, isNotNull);
    expect(
      t2.queryPlannerExecution!.plan.dateFrom,
      DateTime(2026, 8, 24),
      reason: 'amanhã a partir de 2026-08-23 é 2026-08-24',
    );
  });

  test('3 negação: "não" cancela a pendência sem chamar o modelo', () async {
    final modelPort = _EchoPort(
      (request) =>
          'Se você me autorizar, posso consultar os equipamentos. '
          'Quer que eu faça essa consulta?',
    );
    final modulePort = _SyntheticModuleQueryPort();
    final pipeline = PlayLocalPipeline(
      capabilities: caps,
      moduleQueryPort: modulePort,
      modelOrchestrator: LocalPlayModelOrchestrator(
        port: modelPort,
        moduleQueryPort: modulePort,
      ),
      clock: () => DateTime(2026, 8, 23, 12),
    );

    await pipeline.process('quais equipamentos estão em manutenção?');
    expect(modelPort.requests.length, 1);

    final t2 = await pipeline.process('não');
    expect(t2.operationalMemory!.pendingAuthorization, isFalse);
    expect(t2.replyText, contains('Não vou executar'));
    expect(
      modelPort.requests.length,
      1,
      reason: 'a negação não pode disparar uma nova consulta ao modelo',
    );
  });

  test(
    '4 segurança: "sim" sem pendência não dispara ação nem registra pendência',
    () async {
      final modelPort = _EchoPort((request) => 'Olá! Como posso ajudar?');
      final modulePort = _SyntheticModuleQueryPort();
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: modelPort,
          moduleQueryPort: modulePort,
        ),
        clock: () => DateTime(2026, 8, 23, 12),
      );

      final t1 = await pipeline.process('bom dia');
      expect(t1.operationalMemory!.pendingAuthorization, isFalse);
      expect(t1.operationalMemory!.currentTopic, isNull);

      final t2 = await pipeline.process('sim');
      expect(t2.operationalMemory!.pendingAuthorization, isFalse);
      expect(t2.modelReplyUsed, isTrue);
      expect(t2.altersErp, isFalse);
      expect(t2.executes, isFalse);
    },
  );

  test(
    '5 correção: "não, é o outro evento" limpa o contexto anterior',
    () async {
      final modelPort = _EchoPort((request) => 'Certo, me diga mais.');
      final modulePort = _SyntheticModuleQueryPort();
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: modelPort,
          moduleQueryPort: modulePort,
        ),
        clock: () => DateTime(2026, 8, 23, 12),
      );

      await pipeline.process('Como está minha agenda esta semana?');
      final t2 = await pipeline.process('não, estou falando do outro evento');
      // O contexto operacional anterior foi substituído (tópico anterior limpo).
      expect(t2.operationalMemory!.currentModule, isNull);
      expect(t2.operationalMemory!.currentTopic, isNull);
    },
  );

  test(
    '6 R3: pendência antiga Cliente → nova solicitação Estoque com '
    '"Deseja que eu faça essa verificação?" → "autorizado" resolve Estoque',
    () async {
      var equipmentCalls = 0;
      final modelPort = _EchoPort((request) {
        final text = request.lastUserText.toLowerCase();
        if (text.contains('cliente ana') || text.contains('cliente')) {
          return 'Posso consultar os dados da cliente Ana. '
              'Se você me autorizar, posso buscar essas informações?';
        }
        if (text.contains('equipamento')) {
          equipmentCalls++;
          if (equipmentCalls == 1) {
            return 'No momento, não consigo verificar equipamentos em '
                'manutenção, pois esse módulo ainda não está integrado ao '
                'assistente para consultas automáticas. Deseja que eu faça '
                'essa verificação?';
          }
          return 'Verifiquei os dados de equipamentos: ainda não há '
              'leitura automatizada habilitada para esse módulo no '
              'assistente.';
        }
        return 'Consultei os dados do OPPER PRO para você.';
      });
      final modulePort = _SyntheticModuleQueryPort();
      final pipeline = PlayLocalPipeline(
        capabilities: caps,
        moduleQueryPort: modulePort,
        modelOrchestrator: LocalPlayModelOrchestrator(
          port: modelPort,
          moduleQueryPort: modulePort,
        ),
        clock: () => DateTime(2026, 8, 23, 12),
      );

      // Turno 1: pendência antiga de Cliente.
      final t1 = await pipeline.process(
        'verifique se meu evento tem o cliente Ana',
      );
      expect(t1.operationalMemory!.pendingAuthorization, isTrue);
      expect(t1.operationalMemory!.pendingModule, 'Clientes');

      // Turno 2: nova solicitação independente de Estoque gera NOVA pendência.
      final t2 = await pipeline.process('algum equipamento em manutenção');
      expect(t2.operationalMemory!.pendingAuthorization, isTrue);
      expect(
        t2.operationalMemory!.pendingModule,
        'Estoque',
        reason: 'a nova pendência substitui a antiga de Clientes',
      );
      expect(
        t2.operationalMemory!.pendingQuestion,
        'algum equipamento em manutenção',
      );

      // Turno 3: "autorizado" deve resolver Estoque, NUNCA Clientes/Ana Souza.
      final t3 = await pipeline.process('autorizado');
      expect(modelPort.requests.length, 3);
      final lastRequest = modelPort.requests.last.lastUserText;
      expect(
        lastRequest,
        contains('Pergunta do usuário: algum equipamento em manutenção'),
        reason: 'o modelo recebe a pergunta do último turno, não "autorizado"',
      );
      expect(lastRequest, isNot(contains('cliente Ana')));
      expect(lastRequest, isNot(contains('Ana Souza')));
      expect(lastRequest, isNot(contains('módulo: Clientes')));
      // Mesmo que o modelo volte a pedir autorização (Estoque não integrado),
      // a pendência re-registrada é SEMPRE do módulo do último turno.
      expect(t3.operationalMemory!.pendingModule, 'Estoque');
      expect(
        t3.operationalMemory!.pendingQuestion,
        'algum equipamento em manutenção',
      );
    },
  );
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

/// Synthetic read port with fictional records (no ERP, no PII).
class _SyntheticModuleQueryPort implements PlayModuleQueryPort {
  final List<PlayModuleQueryRequest> requests = [];

  @override
  Future<PlayModuleQueryResult> query({
    required PlayModuleQueryRequest request,
    required AssistantCapabilities capabilities,
  }) async {
    requests.add(request);
    switch (request.module) {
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
      case PlayModule.equipment:
        return PlayModuleQueryResult(
          module: PlayModule.equipment,
          kind: PlayModuleQueryResultKind.capabilityDisabled,
        );
      default:
        return PlayModuleQueryResult(
          module: request.module,
          kind: PlayModuleQueryResultKind.notFound,
        );
    }
  }
}
