/// CLONAGEM — reproduzir um orçamento mantém a IDENTIDADE comercial dos itens.
///
/// As cópias `ORC-2026-0013`/`ORC-2026-0014` nasceram parecidas com o orçamento
/// de origem (nomes certos) e ao mesmo tempo diferentes dele por dentro: preço
/// zero, nenhum `catalogItemId` e nenhuma composição de pacote. Este teste trava
/// as duas metades do contrato:
///
/// 1. a LEITURA entrega `catalogItemId` (item e componentes) para que a cópia
///    possa ser fiel;
/// 2. a ESCRITA persiste `catalogItemId` e `packageComponents` quando o reasoner
///    os repassa — sem transformar item simples em pacote e sem inventar nada.
///
/// O banco oficial não participa: tudo roda sobre o repositório fake.
library;

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../equipment/fakes/fake_equipment_repository.dart';
import '../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../fakes/fake_quote_repository.dart';
import '../quotes_test_helpers.dart';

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

/// Guarda o payload exato da última leitura — é o contrato que a cópia consome.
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

/// Reasoner que copia a leitura **campo a campo**, como um clone fiel deve ser.
///
/// Nada aqui é conhecido de cabeça: nome, unidade, quantidade, preço,
/// `catalogItemId` e `packageComponents` saem do resultado da leitura.
class _FaithfulCloneReasoner implements AgentReasoner {
  _FaithfulCloneReasoner(this.read);

  final _RecordingReadTool read;
  static const String sourceNumber = 'ORC-2026-0006';
  bool _readProposed = false;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    final calledTools = request.messages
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

    if (!calledTools.contains('create_quote')) {
      final data = read.lastData!;
      final items = (data['items']! as List).cast<Map<String, Object?>>();
      return AgentReasonerResponse(
        toolCalls: [
          AgentToolCall(
            id: 'call-create-1',
            name: 'create_quote',
            arguments: {
              'clientDisplayName': 'Cliente Provisório',
              'items': [
                for (final item in items)
                  {
                    'name': item['name'],
                    'unit': item['unit'],
                    'quantity': item['quantity'],
                    'unitPriceCents': item['unitPriceCents'],
                    if (item['catalogItemId'] != null)
                      'catalogItemId': item['catalogItemId'],
                    if (item['components'] != null)
                      'packageComponents': item['components'],
                  },
              ],
              'discountCents': data['discountCents'],
              'freightCents': data['freightCents'],
            },
          ),
        ],
      );
    }

    return const AgentReasonerResponse(
      content: 'Cópia criada com a mesma identidade do orçamento de origem.',
    );
  }
}

/// Origem do teste: o `ORC-2026-0006` real (8 itens, 2 pacotes), com
/// `catalogItemId` em **todos** os itens e componentes — é exatamente a
/// informação que a cópia precisa carregar.
Quote _sourceQuoteWithCatalogIds() {
  final base = sampleQuote006(createdAt: DateTime(2026, 8, 1));
  var catalogSequence = 0;
  final items = <QuoteLineItem>[];
  for (final item in base.items) {
    catalogSequence++;
    final sourceComponents = item.packageComponents;
    items.add(
      item.copyWith(
        catalogItemId: 'cat-item-$catalogSequence',
        packageComponents: sourceComponents == null
            ? null
            : [
                for (var index = 0; index < sourceComponents.length; index++)
                  sourceComponents[index].copyWith(
                    catalogItemId:
                        'cat-comp-$catalogSequence-${index + 1}',
                  ),
              ],
      ),
    );
  }
  return base.copyWith(items: items);
}

void main() {
  var now = DateTime(2026, 10, 20, 8, 0);
  DateTime clock() => now;

  late FakeQuoteRepository repository;
  late _RecordingReadTool readTool;

  setUp(() {
    now = DateTime(2026, 10, 20, 8, 0);
    repository = FakeQuoteRepository(
      initialQuotes: [_sourceQuoteWithCatalogIds()],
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

  AgentCoreEngine buildEngine() {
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
      reasoner: _FaithfulCloneReasoner(readTool),
      executor: AgentToolRouter([readTool, ModuleWriteAgentTool(port)]),
      tools: const AgentToolRegistry().enabled(capabilities: caps),
      capabilities: caps,
      clock: clock,
    );
  }

  AgentTurn turn(String text, {bool confirmed = false, AgentSession? session}) =>
      AgentTurn(
        text: text,
        session: session ?? AgentSession(id: 'sessao-clone'),
        userConfirmed: confirmed,
      );

  group('clonagem com valores preserva identidade', () {
    test('a leitura entrega catalogItemId do item e dos componentes', () async {
      final engine = buildEngine();
      await engine.run(turn('Reproduza o orçamento 006'));

      final payload = readTool.lastData!;
      final items = (payload['items']! as List).cast<Map<String, Object?>>();

      // Todo item comercial lido tem id de catálogo.
      for (final item in items) {
        expect(
          item['catalogItemId'],
          isNotNull,
          reason: 'item "${item['name']}" precisa do id do catálogo',
        );
      }

      // E os pacotes trazem o id dos componentes.
      final kit = items.firstWhere(
        (item) => item['name'] == 'KIT ILUMINAÇÃO CÊNICA',
      );
      final components = (kit['components']! as List).cast<Map<String, Object?>>();
      expect(components, isNotEmpty);
      for (final component in components) {
        expect(component['catalogItemId'], isNotNull);
        expect(component['typeLabel'], isNotNull);
        expect(component['categoryLabel'], isNotNull);
      }
    });

    test('a cópia mantém itens, preços, catálogo e composição dos pacotes',
        () async {
      final engine = buildEngine();
      final session = AgentSession(id: 'sessao-clone');

      await engine.run(turn('Reproduza o orçamento 006', session: session));
      final committed = await engine.run(
        turn('sim', confirmed: true, session: session),
      );
      expect(committed.executes, isTrue);
      expect(committed.verified, isTrue);

      final source = await repository.findById('quote-006');
      final clone = (await repository.listAll())
          .firstWhere((quote) => quote.id != 'quote-006');

      // Mesmo contrato comercial…
      expect(clone.items, hasLength(source!.items.length));
      expect(
        clone.items.map((item) => item.name),
        source.items.map((item) => item.name),
      );
      expect(
        clone.items.map((item) => item.unitPriceCents),
        source.items.map((item) => item.unitPriceCents),
      );
      expect(
        clone.items.map((item) => item.quantity),
        source.items.map((item) => item.quantity),
      );
      // …e a MESMA identidade.
      expect(
        clone.items.map((item) => item.catalogItemId),
        source.items.map((item) => item.catalogItemId),
        reason: 'a cópia precisa continuar apontando para o mesmo catálogo',
      );
      expect(clone.subtotalCents, source.subtotalCents);
      expect(clone.discountCents, source.discountCents);
      expect(clone.totalCents, source.totalCents);

      // Pacotes: a composição viaja inteira.
      for (var index = 0; index < source.items.length; index++) {
        final sourceItem = source.items[index];
        final cloneItem = clone.items[index];
        if (!sourceItem.isPackageLine) {
          expect(
            cloneItem.packageComponents,
            isNull,
            reason: 'item simples não pode virar pacote',
          );
          continue;
        }
        expect(cloneItem.packageComponents, isNotNull);
        expect(
          cloneItem.packageComponents!.map((c) => c.name),
          sourceItem.packageComponents!.map((c) => c.name),
        );
        expect(
          cloneItem.packageComponents!.map((c) => c.quantityPerPackage),
          sourceItem.packageComponents!.map((c) => c.quantityPerPackage),
        );
        expect(
          cloneItem.packageComponents!.map((c) => c.catalogItemId),
          sourceItem.packageComponents!.map((c) => c.catalogItemId),
        );
        expect(
          cloneItem.packageComponents!.map((c) => c.typeLabel),
          sourceItem.packageComponents!.map((c) => c.typeLabel),
        );
        expect(
          cloneItem.packageComponents!.map((c) => c.categoryLabel),
          sourceItem.packageComponents!.map((c) => c.categoryLabel),
        );
      }
    });

    test('item sem composição declarada não é promovido a pacote', () async {
      final engine = buildEngine();
      final session = AgentSession(id: 'sessao-clone');
      await engine.run(turn('Reproduza o orçamento 006', session: session));
      await engine.run(turn('sim', confirmed: true, session: session));

      final clone = (await repository.listAll())
          .firstWhere((quote) => quote.id != 'quote-006');
      final simpleItems = clone.items.where((item) => !item.isPackageLine);
      expect(simpleItems, isNotEmpty);
      for (final item in simpleItems) {
        expect(item.packageComponents, isNull);
      }
    });

    test('a origem continua intacta depois da clonagem', () async {
      final engine = buildEngine();
      final session = AgentSession(id: 'sessao-clone');
      await engine.run(turn('Reproduza o orçamento 006', session: session));
      await engine.run(turn('sim', confirmed: true, session: session));

      final source = await repository.findById('quote-006');
      expect(source, isNotNull);
      expect(source!.number, 'ORC-2026-0006');
      expect(source.items, hasLength(8));
      expect(source.subtotalCents, 880000);
      expect(source.discountCents, 280000);
      expect(source.totalCents, 600000);
      expect(await repository.listAll(), hasLength(2));
    });
  });

  group('composição vinda do modelo', () {
    late QuoteCreateWritePort port;

    setUp(() {
      final service = QuoteDraftCreationService(repository, clock: clock);
      port = QuoteCreateWritePort(
        createDraft: service.createDraft,
        readById: repository.findById,
        listAll: repository.listAll,
        companySnapshotPort: _FakeIssuerPort(),
        clock: clock,
      );
    });

    test('persiste packageComponents e mantém item simples simples', () async {
      final outcome = await port.execute({
        'clientDisplayName': 'Cliente Provisório',
        'items': [
          {
            'name': 'KIT ILUMINAÇÃO CÊNICA',
            'unit': 'Pacote',
            'quantity': 1,
            'unitPriceCents': 100000,
            'catalogItemId': 'cat-kit-iluminacao',
            'packageComponents': [
              {
                'name': 'PAR LED 18X15',
                'unit': 'Unidade',
                'catalogItemId': 'cat-par-led',
                'typeLabel': 'Equipamento',
                'categoryLabel': 'Iluminação',
                'quantityPerPackage': 20,
              },
            ],
          },
          {
            'name': 'MOVING HEAD 9R',
            'unit': 'Unidade',
            'quantity': 2,
            'unitPriceCents': 10000,
            'catalogItemId': 'cat-moving',
          },
        ],
      });

      expect(outcome.succeeded, isTrue);
      final created = (await repository.listAll()).last;
      expect(created.items, hasLength(2));

      final kit = created.items.first;
      expect(kit.catalogItemId, 'cat-kit-iluminacao');
      expect(kit.isPackageLine, isTrue);
      expect(kit.packageComponents, hasLength(1));
      expect(kit.packageComponents!.single.name, 'PAR LED 18X15');
      expect(kit.packageComponents!.single.catalogItemId, 'cat-par-led');
      expect(kit.packageComponents!.single.quantityPerPackage, 20);
      expect(kit.packageComponents!.single.typeLabel, 'Equipamento');
      expect(kit.packageComponents!.single.categoryLabel, 'Iluminação');

      final moving = created.items.last;
      expect(moving.catalogItemId, 'cat-moving');
      expect(moving.isPackageLine, isFalse);
      expect(created.subtotalCents, 120000);
      expect(created.totalCents, 120000);
    });

    test('lista de composição vazia não marca o item como pacote', () async {
      final outcome = await port.execute({
        'clientDisplayName': 'Cliente Provisório',
        'items': [
          {
            'name': 'MOVING HEAD 9R',
            'unit': 'Unidade',
            'quantity': 1,
            'unitPriceCents': 10000,
            'packageComponents': const [],
          },
        ],
      });
      expect(outcome.succeeded, isTrue);
      final created = (await repository.listAll()).last;
      expect(created.items.single.isPackageLine, isFalse);
    });
  });
}
