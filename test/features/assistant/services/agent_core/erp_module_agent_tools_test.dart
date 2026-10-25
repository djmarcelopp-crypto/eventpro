/// OMO-1 — leitura de itens e valores de orçamento pelo DJ PRO AI.
///
/// Regressão da falha demonstrada: o agente conhecia os oito itens do
/// `ORC-2026-0006`, as quantidades e o total de R$ 6.000,00, mas afirmava não
/// conseguir recuperar os preços unitários — e por isso propunha reduzir os
/// oito itens a um único item fechado.
///
/// Causa raiz: `list_quote_equipment` devolvia apenas nome, quantidade e
/// unidade. Os preços existiam (e existem) em `quote_line_items`, mas eram
/// descartados na serialização da ferramenta. Estes testes fixam o contrato
/// corrigido: preço unitário e total de linha por item, mais o resumo monetário
/// do orçamento (subtotal, desconto, frete, total).
library;

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../equipment/fakes/fake_equipment_repository.dart';
import '../../../equipment/fakes/fake_quote_equipment_repository.dart';
import '../../../quotes/fakes/fake_quote_repository.dart';
import '../../../quotes/quotes_test_helpers.dart';

AgentToolCall _call(String name, Map<String, Object?> arguments) =>
    AgentToolCall(id: 'call-1', name: name, arguments: arguments);

AgentToolContext _context() => AgentToolContext(
  session: AgentSession(id: 'sessao-omo-1'),
  userText: 'reproduza o orçamento 006',
);

void main() {
  late FakeQuoteRepository repository;
  late ListQuoteEquipmentAgentTool listTool;

  setUp(() {
    // Semeadura pelo construtor: `insert` regenera o número público, e aqui o
    // número real do caso (ORC-2026-0006) faz parte da regressão.
    repository = FakeQuoteRepository(
      initialQuotes: [sampleQuote006(createdAt: DateTime(2026, 8, 1))],
    );
    listTool = ListQuoteEquipmentAgentTool(
      repository,
      FakeQuoteEquipmentRepository(),
      FakeEquipmentRepository(),
    );
  });

  group('OMO-1 list_quote_equipment', () {
    test('devolve os oito itens com preço unitário e total de linha', () async {
      final result = await listTool.handle(
        _call('list_quote_equipment', {'quoteNumber': 'ORC-2026-0006'}),
        _context(),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map<String, Object?>;
      expect(data['totalItems'], 8);
      expect(data['source'], 'quote_graph');

      final items = (data['items']! as List).cast<Map<String, Object?>>();
      expect(items, hasLength(8));

      // Os valores reais gravados para o ORC-2026-0006, item a item.
      const expected = <String, (num, int, int)>{
        'DJ': (1, 40000, 40000),
        'KIT ILUMINAÇÃO CÊNICA': (1, 100000, 100000),
        'KIT PAINEL DE LED P3.9 2X3': (1, 190000, 190000),
        'PRATICÁVEL': (4, 20000, 80000),
        'PAR LED 18X15': (10, 5000, 50000),
        'RIDER BANDA SIMPLIFICADO': (1, 300000, 300000),
        'STROOBO 1000w': (6, 10000, 60000),
        'MOVING HEAD 9R': (6, 10000, 60000),
      };

      for (final item in items) {
        final name = item['name']! as String;
        final tuple = expected[name];
        expect(tuple, isNotNull, reason: 'item inesperado: $name');
        expect(item['quantity'], tuple!.$1, reason: 'quantidade de $name');
        expect(item['unitPriceCents'], tuple.$2, reason: 'preço unitário');
        expect(item['lineTotalCents'], tuple.$3, reason: 'total da linha');
      }

      final sum = items.fold<int>(
        0,
        (acc, item) => acc + (item['lineTotalCents']! as int),
      );
      expect(sum, 880000, reason: 'Σ itens deve ser o subtotal real');
    });

    test('devolve o resumo monetário que explica o total com desconto', () async {
      final result = await listTool.handle(
        _call('list_quote_equipment', {'quoteNumber': 'ORC-2026-0006'}),
        _context(),
      );

      final data = result.data! as Map<String, Object?>;
      // O total (600000) não é a soma dos itens (880000): existe desconto de
      // 280000. Sem esses três números o agente só via o valor final e concluía
      // que os itens deveriam somá-lo.
      expect(data['subtotalCents'], 880000);
      expect(data['discountCents'], 280000);
      expect(data['freightCents'], 0);
      expect(data['totalCents'], 600000);
    });

    test('aceita o id do orçamento e mantém o preço na linha do pacote', () async {
      final result = await listTool.handle(
        _call('list_quote_equipment', {'quoteId': 'quote-006'}),
        _context(),
      );

      final items = ((result.data! as Map<String, Object?>)['items']! as List)
          .cast<Map<String, Object?>>();
      final kit = items.firstWhere(
        (item) => item['name'] == 'KIT ILUMINAÇÃO CÊNICA',
      );
      expect(kit['isPackage'], isTrue);
      expect(kit['unitPriceCents'], 100000);
      expect(kit['lineTotalCents'], 100000);

      // O componente não tem preço gravado (o dinheiro vive na linha do
      // pacote). Nada é inventado para ele.
      final components = (kit['components']! as List).cast<Map<String, Object?>>();
      expect(components, hasLength(1));
      expect(components.single['name'], 'PAR LED 18X15');
      expect(components.single['quantityPerPackage'], 20);
      expect(components.single.containsKey('unitPriceCents'), isFalse);
      expect(components.single.containsKey('lineTotalCents'), isFalse);
    });
  });

  group('OMO-1 find_quote', () {
    test('publica subtotal e desconto, não apenas o total', () async {
      final result = await FindQuoteAgentTool(repository).handle(
        _call('find_quote', {'quoteNumber': 'ORC-2026-0006'}),
        _context(),
      );

      expect(result.ok, isTrue);
      final records = ((result.data! as Map<String, Object?>)['records']! as List)
          .cast<Map<String, Object?>>();
      expect(records, hasLength(1));
      final record = records.single;
      expect(record['totalCents'], 600000);
      expect(record['subtotalCents'], 880000);
      expect(record['discountCents'], 280000);
      expect(record['freightCents'], 0);
    });
  });
}
