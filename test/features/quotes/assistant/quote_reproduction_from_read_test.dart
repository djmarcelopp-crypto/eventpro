/// OMO-1 — reprodução de um orçamento existente a partir da leitura real.
///
/// Prova, em ambiente isolado, o fluxo que a falha do DJ PRO AI interrompia:
///
/// 1. `list_quote_equipment` lê o `ORC-2026-0006` e devolve os oito itens com
///    preço unitário, além do subtotal e do desconto gravados.
/// 2. O reasoner monta o `create_quote` **com os valores lidos** — nenhum preço
///    é digitado pelo usuário, nenhum total é inventado, nada é distribuído.
/// 3. O write guard exige confirmação; confirmado, o orçamento é persistido.
/// 4. A leitura de volta confirma oito itens discriminados e o total de
///    R$ 6.000,00.
///
/// O banco oficial não participa: tudo roda sobre um repositório fake.
library;

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../fakes/fake_quote_repository.dart';
import '../quotes_test_helpers.dart';

/// Fake issuer port: nenhum asset de logo é necessário.
class _FakeIssuerPort implements AssistantQuoteCompanySnapshotPort {
  @override
  Future<QuoteNewDraftCompanySnapshotResult> capture({
    required String quoteId,
    required DateTime timestamp,
  }) async {
    return QuoteNewDraftCompanySnapshotResult(
      snapshot: QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'MARCELO PP FESTAS & EVENTOS',
          cnpjDigits: '06094656000105',
        ),
        contact: const QuoteCompanyContact(),
        address: const QuoteCompanyAddress(),
        captureStatus: QuoteCompanyCaptureStatus.configured,
        capturedAt: timestamp,
      ),
      copiedLogoReference: 'logo-$quoteId.png',
    );
  }

  @override
  Future<void> rollback(QuoteNewDraftCompanySnapshotResult? captured) async {}
}

/// Envolve a ferramenta de leitura real para guardar o que ela devolveu.
class _RecordingReadTool implements AgentToolHandler {
  _RecordingReadTool(this._inner);

  final ListQuoteEquipmentAgentTool _inner;
  Map<String, Object?>? lastData;

  @override
  String get name => _inner.name;

  @override
  AgentToolKind get kind => _inner.kind;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final result = await _inner.handle(call, context);
    if (result.data is Map<String, Object?>) {
      lastData = result.data! as Map<String, Object?>;
    }
    return result;
  }
}

/// Reasoner roteirizado: lê o orçamento-fonte e propõe a reprodução usando
/// exatamente os valores lidos. Nada é conhecido "de cabeça" pelo script — o
/// payload do `create_quote` é derivado do resultado da leitura.
class _ReproductionReasoner implements AgentReasoner {
  _ReproductionReasoner(this.read);

  final _RecordingReadTool read;
  static const String sourceNumber = 'ORC-2026-0006';

  bool _readProposed = false;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    final toolNames = request.messages
        .where((message) => message.role.isTool)
        .map((message) => message.name)
        .toSet();

    if (!_readProposed) {
      _readProposed = true;
      return AgentReasonerResponse(
        toolCalls: [
          AgentToolCall(
            id: 'call-read-1',
            name: 'list_quote_equipment',
            arguments: {'quoteNumber': sourceNumber},
          ),
        ],
      );
    }

    if (!toolNames.contains('create_quote')) {
      final data = read.lastData!;
      final items = (data['items']! as List).cast<Map<String, Object?>>();
      return AgentReasonerResponse(
        toolCalls: [
          AgentToolCall(
            id: 'call-create-1',
            name: 'create_quote',
            arguments: {
              'clientDisplayName': 'Cliente Provisório',
              'clientType': 'individual',
              // Preços e quantidades vindos da leitura — não do usuário.
              'items': [
                for (final item in items)
                  {
                    'name': item['name'],
                    'unit': item['unit'],
                    'quantity': item['quantity'],
                    'unitPriceCents': item['unitPriceCents'],
                  },
              ],
              'discountCents': data['discountCents'],
              'freightCents': data['freightCents'],
            },
          ),
        ],
      );
    }

    return AgentReasonerResponse(
      content: 'Orçamento equivalente criado com os itens do orçamento de origem.',
    );
  }
}

/// Reasoner que reproduz o que o modelo fez quando não leu os preços: lê os
/// itens do orçamento de origem e depois manda o `create_quote` com nome,
/// unidade e quantidade — mas **sem** `unitPriceCents`. É o payload que
/// produziu o `ORC-2026-0014` de R$ 0,00.
class _UnpricedReasoner implements AgentReasoner {
  _UnpricedReasoner(this.read);

  final _RecordingReadTool read;
  static const String sourceNumber = 'ORC-2026-0006';
  bool _readProposed = false;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    final toolNames = request.messages
        .where((message) => message.role.isTool)
        .map((message) => message.name)
        .toSet();

    if (!_readProposed) {
      _readProposed = true;
      return AgentReasonerResponse(
        toolCalls: [
          AgentToolCall(
            id: 'call-read-1',
            name: 'list_quote_equipment',
            arguments: {'quoteNumber': sourceNumber},
          ),
        ],
      );
    }

    if (!toolNames.contains('create_quote')) {
      final items = (read.lastData!['items']! as List)
          .cast<Map<String, Object?>>();
      return AgentReasonerResponse(
        toolCalls: [
          AgentToolCall(
            id: 'call-create-1',
            name: 'create_quote',
            arguments: {
              'clientDisplayName': 'Cliente Provisório',
              // Sem preço: apenas nome, unidade e quantidade.
              'items': [
                for (final item in items)
                  {
                    'name': item['name'],
                    'unit': item['unit'],
                    'quantity': item['quantity'],
                  },
              ],
            },
          ),
        ],
      );
    }

    return AgentReasonerResponse(
      content: 'Faltou o preço unitário dos itens do orçamento.',
    );
  }
}

void main() {
  var now = DateTime(2026, 10, 16, 9, 0);
  DateTime clock() => now;

  late FakeQuoteRepository repository;
  late _RecordingReadTool readTool;

  setUp(() {
    now = DateTime(2026, 10, 16, 9, 0);
    // O orçamento-fonte é semeado já com o número real: `insert` regenera o
    // número público e aqui ele faz parte da regressão.
    repository = FakeQuoteRepository(
      initialQuotes: [sampleQuote006(createdAt: DateTime(2026, 8, 1))],
    );
    readTool = _RecordingReadTool(
      ListQuoteEquipmentAgentTool(
        repository,
        FakeQuoteEquipmentRepository(),
        FakeEquipmentRepository(),
      ),
    );
  });

  AssistantCapabilities capabilities() => AssistantCapabilities.localPlayUi()
      .copyWith(canExecuteCreateQuote: true);

  AgentCoreEngine buildEngine({AgentReasoner? reasoner}) {
    final service = QuoteDraftCreationService(repository, clock: clock);
    final port = QuoteCreateWritePort(
      createDraft: service.createDraft,
      readById: repository.findById,
      listAll: repository.listAll,
      companySnapshotPort: _FakeIssuerPort(),
      clock: clock,
    );
    final caps = capabilities();
    return AgentCoreEngine(
      reasoner: reasoner ?? _ReproductionReasoner(readTool),
      executor: AgentToolRouter([readTool, ModuleWriteAgentTool(port)]),
      tools: const AgentToolRegistry().enabled(capabilities: caps),
      capabilities: caps,
      clock: clock,
    );
  }

  AgentTurn turn(String text, {bool confirmed = false, AgentSession? session}) =>
      AgentTurn(
        text: text,
        session: session ?? AgentSession(id: 'sessao-omo-1'),
        userConfirmed: confirmed,
      );

  group('OMO-1 reprodução do ORC-2026-0006', () {
    test('lê os preços reais, propõe e só grava após confirmação', () async {
      final engine = buildEngine();
      final session = AgentSession(id: 'sessao-omo-1');

      final proposed = await engine.run(
        turn('Reproduza o orçamento 006', session: session),
      );

      // A leitura devolveu valores usáveis e nenhuma gravação aconteceu.
      expect(readTool.lastData, isNotNull);
      expect(readTool.lastData!['totalItems'], 8);
      expect(readTool.lastData!['discountCents'], 280000);
      expect(proposed.stopReason, AgentStopReason.needsConfirmation);
      expect(proposed.altersErp, isFalse);
      expect(await repository.listAll(), hasLength(1));

      final committed = await engine.run(
        turn('sim', confirmed: true, session: session),
      );

      expect(committed.executes, isTrue);
      expect(committed.verified, isTrue);

      final quotes = await repository.listAll();
      expect(quotes, hasLength(2), reason: 'origem + reprodução, nada além');

      final created = quotes.firstWhere((q) => q.id != 'quote-006');
      // Oito itens discriminados — não um item fechado com o total.
      expect(created.items, hasLength(8));
      expect(created.items.map((item) => item.name), [
        'DJ',
        'KIT ILUMINAÇÃO CÊNICA',
        'KIT PAINEL DE LED P3.9 2X3',
        'PRATICÁVEL',
        'PAR LED 18X15',
        'RIDER BANDA SIMPLIFICADO',
        'STROOBO 1000w',
        'MOVING HEAD 9R',
      ]);
      expect(created.items.map((item) => item.unitPriceCents), [
        40000,
        100000,
        190000,
        20000,
        5000,
        300000,
        10000,
        10000,
      ]);
      expect(created.items.map((item) => item.quantity), [1, 1, 1, 4, 10, 1, 6, 6]);
      expect(created.items.map((item) => item.lineTotalCents), [
        40000,
        100000,
        190000,
        80000,
        50000,
        300000,
        60000,
        60000,
      ]);
      expect(created.subtotalCents, 880000);
      expect(created.discountCents, 280000);
      expect(created.totalCents, 600000);
    });

    test('leitura de volta confirma os valores persistidos', () async {
      final engine = buildEngine();
      final session = AgentSession(id: 'sessao-omo-1');

      await engine.run(turn('Reproduza o orçamento 006', session: session));
      final committed = await engine.run(
        turn('sim', confirmed: true, session: session),
      );

      expect(committed.verified, isTrue);
      final created = (await repository.listAll())
          .firstWhere((q) => q.id != 'quote-006');
      final reread = await repository.findById(created.id);

      expect(reread, isNotNull);
      expect(reread!.items, hasLength(8));
      expect(
        reread.items.fold<int>(0, (sum, item) => sum + item.lineTotalCents),
        reread.subtotalCents,
        reason: 'a soma dos itens relidos é o subtotal relido',
      );
      expect(
        reread.subtotalCents - reread.discountCents + reread.freightCents,
        reread.totalCents,
      );
      expect(reread.totalCents, 600000);
    });

    test('o orçamento de origem permanece intacto', () async {
      final engine = buildEngine();
      final session = AgentSession(id: 'sessao-omo-1');

      await engine.run(turn('Reproduza o orçamento 006', session: session));
      await engine.run(turn('sim', confirmed: true, session: session));

      final source = await repository.findById('quote-006');
      expect(source, isNotNull);
      expect(source!.number, 'ORC-2026-0006');
      expect(source.items, hasLength(8));
      expect(source.subtotalCents, 880000);
      expect(source.discountCents, 280000);
      expect(source.totalCents, 600000);
    });

    test('itens sem preço fazem o agente PERGUNTAR, nunca gravar R\$ 0,00', () async {
      // Este é o cenário do ORC-2026-0014: o modelo lê os itens e propõe os
      // oito sem preço. Antes, isso virava um rascunho de R$ 0,00 com sucesso
      // reportado; agora o turno para pedindo o dado que falta.
      final engine = buildEngine(reasoner: _UnpricedReasoner(readTool));
      final session = AgentSession(id: 'sessao-omo-1');

      final result = await engine.run(
        turn('Reproduza o orçamento 006', session: session),
      );

      expect(result.stopReason, AgentStopReason.needsInput);
      expect(result.executes, isFalse);
      expect(result.altersErp, isFalse);
      expect(result.replyText, contains('preço'));
      // Nada foi gravado: o orçamento de origem continua sendo o único.
      expect(await repository.listAll(), hasLength(1));
    });
  });
}
