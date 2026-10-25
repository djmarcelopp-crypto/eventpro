// FASE 4D — o que o MODELO REAL recebe para decidir chamar uma ferramenta.
//
// O modelo não conhece o ERP: ele só vê (a) o system prompt que o Agent Core
// monta, (b) o nome/descrição/schema de cada tool e (c) o histórico. Quando um
// pedido operacional ("liste os últimos orçamentos") vira conversa, a causa
// costuma estar exatamente aí — e estes testes travam esse contrato para que a
// orientação não seja perdida numa refatoração futura.
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// Captura a requisição e responde com um tool call, encerrando o loop em um
/// passo. Existe para ler o que o modelo veria, sem rede.
class _CapturingReasoner implements AgentReasoner {
  final List<AgentReasonerRequest> requests = [];

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    requests.add(request);
    if (requests.length > 1) {
      return const AgentReasonerResponse(content: 'pronto');
    }
    return const AgentReasonerResponse(
      toolCalls: [
        AgentToolCall(id: 'c1', name: 'search_quotes', arguments: {}),
      ],
    );
  }
}

AgentSession _session() => AgentSession();

Future<AgentReasonerRequest> _capturedRequest(List<AgentTool> tools) async {
  final reasoner = _CapturingReasoner();
  final engine = AgentCoreEngine(
    reasoner: reasoner,
    executor: AgentToolRouter([
      _StubReadTool(),
    ]),
    tools: tools,
    capabilities: AssistantCapabilities.localPlayUi(),
  );
  await engine.run(
    AgentTurn(text: 'Liste os 5 últimos orçamentos.', session: _session()),
  );
  return reasoner.requests.first;
}

/// Handler inerte: o executor precisa aceitar a chamada, o teste só lê o prompt.
class _StubReadTool implements AgentToolHandler {
  @override
  String get name => 'search_quotes';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async => AgentToolResult(
    callId: call.id,
    name: name,
    ok: true,
    data: const {'records': <Object>[]},
  );
}

void main() {
  group('FASE 4D — diretriz operacional no system prompt', () {
    late String prompt;

    setUp(() async {
      final request = await _capturedRequest(
        const AgentToolRegistry().enabled(
          capabilities: AssistantCapabilities.localPlayUi(),
        ),
      );
      prompt = request.messages.first.content;
    });

    test('diz que um pedido de dados começa pela ferramenta de leitura', () {
      final folded = prompt.toLowerCase();
      expect(folded, contains('primeira'));
      expect(
        folded,
        contains('ferramenta de leitura'),
        reason: 'sem essa regra o modelo responde em prosa ao pedido de dados',
      );
    });

    test('proíbe pedir ao usuário um dado que a ferramenta descobre', () {
      final folded = prompt.toLowerCase();
      expect(folded, contains('não peça ao usuário'));
      expect(folded, contains('número'));
    });

    test('proíbe dizer que não conseguiu quando existe ferramenta capaz', () {
      expect(
        prompt.toLowerCase(),
        contains('não diga que não conseguiu consultar'),
      );
    });

    test('explica o caso "listar sem filtro" (últimos registros)', () {
      final folded = prompt.toLowerCase();
      expect(folded, contains('últimos'));
      expect(folded, contains('sem'));
    });

    test('manda resolver "nele"/"esse orçamento" pelos registros recentes', () {
      final folded = prompt.toLowerCase();
      expect(folded, contains('nele'));
      expect(folded, contains('registros recentes'));
      // A seção só existe quando há histórico: a diretriz não pode prometer um
      // bloco ausente, ou o modelo procura algo que não está lá.
      if (!folded.contains('registros recentes desta conversa')) {
        expect(folded, contains('quando existirem'));
      }
    });

    test('lista as ferramentas disponíveis com nome e descrição', () {
      expect(prompt, contains('Ferramentas disponíveis:'));
      expect(prompt, contains('search_quotes'));
    });

    test('cobre perguntas analíticas sobre registros já listados', () {
      // "Qual desses tem o maior valor?" precisa buscar os valores na
      // ferramenta, não responder de memória.
      final folded = prompt.toLowerCase();
      expect(folded, contains('analíticas'));
      expect(folded, contains('maior/menor valor'));
      expect(folded, contains('novamente a ferramenta'));
    });

    test('não deixa um total informado virar preço unitário de uma linha', () {
      // FASE 4F — o preço unitário vem do catálogo × quantidade. Sem esta
      // regra, "palco 3 x 6 por R$ 2.000" virou 1 × R$ 2.000 em vez de
      // 9 × R$ 200, escondendo a divergência com o preço cadastrado.
      final folded = prompt.toLowerCase();
      expect(folded, contains('preço unitário do catálogo'));
      expect(folded, contains('nunca vira'));
      expect(folded, contains('quantidade pedida pelo usuário'));
      expect(folded, contains('divergência'));
    });
  });

  group('FASE 4D — descrições das tools guiam o modelo', () {
    const registry = AgentToolRegistry();

    AgentTool tool(String wireName) {
      final found = registry.byName(wireName);
      expect(found, isNotNull, reason: 'tool ausente do catálogo: $wireName');
      return found!;
    }

    test('search_quotes diz que sem filtro devolve os últimos orçamentos', () {
      final description = tool('search_quotes').description.toLowerCase();
      expect(description, contains('mais recente'));
      expect(description, contains('últimos'));
      expect(description, contains('sem'));
    });

    test('search_quotes anuncia o valor e serve para perguntas analíticas', () {
      // Sem isto o modelo não associa a ferramenta a VALORES e responde em
      // prosa quando o usuário pergunta qual orçamento é o maior — o turno cai
      // no chatbox legado.
      final description = tool('search_quotes').description.toLowerCase();
      expect(description, contains('totalcents'));
      expect(description, contains('centavos'));
      expect(description, contains('totalbrl'));
      expect(description, contains('analíticas'));
      expect(description, contains('maior valor'));
      // A armadilha: comparar centavos como texto dá o vencedor errado.
      expect(description, contains('nunca como texto'));
    });

    test('get_quote manda buscar o número antes quando ele não foi citado', () {
      final description = tool('get_quote').description.toLowerCase();
      expect(description, contains('search_quotes'));
    });

    test('find_quote aceita a referência natural do usuário', () {
      final description = tool('find_quote').description.toLowerCase();
      expect(description, contains('frase do usuário'));
    });

    test('list_quote_equipment cobre "quais equipamentos estão no orçamento"',
        () {
      final description = tool('list_quote_equipment').description.toLowerCase();
      expect(description, contains('equipamentos'));
      expect(description, contains('quais'));
    });

    test('toda tool do catálogo tem descrição e schema de objeto válido', () {
      for (final definition in PlayToolRegistry.tools) {
        expect(
          definition.description.trim(),
          isNotEmpty,
          reason: '${definition.wireName} sem descrição',
        );
        final schema = registry.byName(definition.wireName)!.toFunctionSchema();
        final function = schema['function']! as Map;
        expect(
          (function['parameters']! as Map)['type'],
          'object',
          reason: '${definition.wireName} com schema inválido para o provider',
        );
      }
    });
  });
}
