import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/agent_core/agent_core_engine.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_reasoner.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_run_result.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_tool_call.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_tool_executor.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_tool_result.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image_inbox.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';

// IMG-1 — a imagem gerada só pode existir na mensagem do turno que a produziu.
//
// O caminho de exibição tem um elo que nenhum outro teste cobre: a imagem viaja
// por um canal lateral (a caixa de turno) e é retirada em um único ponto, o
// `_agentCoreReply`. Se o Agent Core rodar e executar a geração, mas a resposta
// do turno pertencer a outra camada, a retirada nunca acontece — e a imagem
// ficaria pendente na caixa para ser anexada à mensagem de um turno POSTERIOR.
// O usuário veria a imagem de um pedido antigo colada em outra resposta.
//
// Estes testes provam as duas metades da invariante:
//   1. turno não possuído pelo cérebro → a imagem pendente é descartada;
//   2. turno possuído → a imagem é anexada à própria mensagem e a caixa some.

/// Um cérebro controlado: devolve um resultado canônico e responde à pergunta
/// de posse com o que o teste mandar. O foco aqui é o transporte da imagem, não
/// o laço do reasoner (que já tem cobertura própria).
class _CannedConversation extends AgentCoreConversation {
  _CannedConversation({required this.owns})
    : super(
        engine: AgentCoreEngine(
          reasoner: _NeverCalledReasoner(),
          executor: _NoToolsExecutor(),
          tools: const [],
        ),
      );

  final bool owns;

  @override
  bool ownsReply(AgentRunResult result) => owns;

  @override
  Future<AgentRunResult> run(String text, {String correlationId = ''}) async {
    // Sem ferramentas chamadas: é o caso em que o cérebro NÃO é dono da
    // resposta quando o escopo é `allTurns`. O teste decide via [owns].
    return const AgentRunResult(
      replyText: 'resposta do cérebro',
      stopReason: AgentStopReason.completed,
    );
  }
}

class _NeverCalledReasoner implements AgentReasoner {
  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) {
    throw StateError('o reasoner não deve ser chamado neste teste');
  }
}

class _NoToolsExecutor implements AgentToolExecutor {
  @override
  bool hasHandler(String name) => false;

  @override
  AgentWriteToolHandler? writeHandlerFor(String name) => null;

  @override
  Future<AgentToolResult> execute(
    AgentToolCall call,
    AgentToolContext context,
  ) {
    throw StateError('nenhuma ferramenta deve executar neste teste');
  }
}

PlayGeneratedImage _image(String id) => PlayGeneratedImage(
  id: id,
  bytes: Uint8List.fromList(const [1, 2, 3]),
  mimeType: 'image/png',
  prompt: 'prompt sintético',
  providerId: 'local.mock',
  createdAt: DateTime.utc(2026, 10, 15),
);

void main() {
  group('IMG-1 — anexação da imagem gerada ao turno correto', () {
    test('turno não possuído pelo cérebro descarta a imagem pendente', () async {
      final inbox = PlayGeneratedImageInbox();
      // Simula o depósito feito pelo handler da ferramenta durante o turno.
      inbox.add(_image('img-orfa'));
      expect(inbox.pendingCount, 1);

      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        agentCore: _CannedConversation(owns: false),
        generatedImageInbox: inbox,
      );

      final result = await pipeline.process('bom dia', playMessageId: 'p-1');

      expect(
        result.generatedImages,
        isEmpty,
        reason: 'a resposta não é do cérebro: nenhuma imagem pode ser anexada',
      );
      expect(
        inbox.pendingCount,
        0,
        reason: 'a imagem órfã não pode sobrar para o próximo turno',
      );
    });

    test('turno possuído pelo cérebro anexa a imagem à própria mensagem',
        () async {
      final inbox = PlayGeneratedImageInbox();
      inbox.add(_image('img-boa'));

      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        agentCore: _CannedConversation(owns: true),
        generatedImageInbox: inbox,
      );

      final result = await pipeline.process('gere a imagem', playMessageId: 'p-2');

      expect(result.generatedImages, hasLength(1));
      expect(result.generatedImages.single.id, 'img-boa');
      expect(
        inbox.pendingCount,
        0,
        reason: 'a mesma imagem não pode ser anexada a duas mensagens',
      );
    });

    test('sem caixa o pipeline segue intacto (compatibilidade)', () async {
      final pipeline = PlayLocalPipeline(
        capabilities: AssistantCapabilities.localPlayUi(),
        agentCore: _CannedConversation(owns: true),
      );

      final result = await pipeline.process('bom dia', playMessageId: 'p-3');

      expect(result.generatedImages, isEmpty);
      expect(result.replyText, isNotEmpty);
    });
  });
}
