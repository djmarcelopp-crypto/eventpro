import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cérebro controlado: devolve uma resposta de conversa pronta e NÃO reivindica
/// o turno — é exatamente o cenário em que a camada local responderia sozinha.
class _ChattyConversation extends AgentCoreConversation {
  _ChattyConversation(this.reply)
    : super(
        engine: AgentCoreEngine(
          reasoner: _NeverCalledReasoner(),
          executor: _NoToolsExecutor(),
          tools: const [],
        ),
      );

  final String reply;

  @override
  bool ownsReply(AgentRunResult result) => false;

  @override
  Future<AgentRunResult> run(String text, {String correlationId = ''}) async {
    return AgentRunResult(
      replyText: reply,
      stopReason: AgentStopReason.completed,
    );
  }
}

class _NeverCalledReasoner implements AgentReasoner {
  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) {
    throw StateError('o reasoner não é chamado nesta prova');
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
    throw StateError('nenhuma ferramenta deve executar nesta prova');
  }
}

void main() {
  // Produção: `agentCoreCapabilities` deriva de `localPlayUi()`.
  final caps = AssistantCapabilities.localPlayUi();

  PlayLocalPipeline pipeline({required String reply}) => PlayLocalPipeline(
    capabilities: caps,
    agentCore: _ChattyConversation(reply),
    clock: () => DateTime.utc(2026, 10, 30, 20),
  );

  group('conversa fora do script', () {
    test('usa a resposta do cérebro quando o caminho local não tem o que dizer', () async {
      final p = pipeline(
        reply: 'Claro! Para uma festa junina, eu começaria pelo forró e pelo '
            'cardápio de milho. Quer que eu veja o estoque de som?',
      );

      final result = await p.process('me dá ideias para uma festa junina');

      expect(
        result.replyText,
        contains('começaria pelo forró'),
        reason: 'o texto de catálogo ("não entendi") não pode apagar a '
            'resposta que o modelo já havia produzido',
      );
      expect(result.replyText, isNot(contains('Não entendi')));
    });

    test('mantém a resposta local quando ela tem conteúdo próprio', () async {
      final p = pipeline(reply: 'resposta do cérebro que não deve aparecer');

      // Uma consulta de orçamento não via porta externa: o caminho local
      // responde com o próprio conteúdo, e conteúdo nunca é substituído.
      final result = await p.process('qual o total do orçamento ORC-2026-0001?');

      expect(result.replyText, isNot(contains('resposta do cérebro')));
      expect(result.replyText, isNotEmpty);
    });

    test('resposta do cérebro que também é fallback não substitui nada', () async {
      final p = pipeline(reply: 'Não entendi o que você precisa. Pode reformular?');

      final result = await p.process('me dá ideias para uma festa junina');

      expect(result.replyText, isNot('Não entendi o que você precisa. Pode reformular?'));
    });

    test('sem cérebro ligado nada muda', () async {
      final p = PlayLocalPipeline(
        capabilities: caps,
        clock: () => DateTime.utc(2026, 10, 30, 20),
      );

      final result = await p.process('me dá ideias para uma festa junina');

      expect(result.replyText, isNotEmpty);
    });
  });
}
