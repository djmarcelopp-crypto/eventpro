import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_quote_equipment_repository.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_package_component_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Reproduz o bug real: o `DJ PRO AI` não enxergava os itens do orçamento
/// porque `list_quote_equipment` lia a tabela de alocação física de estoque
/// (`quote_equipment`), que fica vazia, em vez dos itens comerciais do
/// orçamento (`quote_line_items` + `quote_line_package_components`).
///
/// O fixture replica a estrutura de `ORC-2026-0006` (8 itens, 2 pacotes com
/// componentes internos) e é persistido em banco Drift **in-memory**. O banco
/// oficial nunca é tocado.
Quote _quoteWithRealItems() {
  final created = DateTime(2026, 9, 30, 10);
  return Quote(
    id: 'quote-orc-0006',
    number: 'IGNORED',
    status: QuoteStatus.approved,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-mv',
      type: QuoteClientType.individual,
      displayName: 'Maria Vitória & Lucas',
    ),
    eventSnapshot: QuoteEventSnapshot(
      name: 'Casamento Maria Vitória & Lucas',
      date: DateTime(2026, 10, 10),
    ),
    items: [
      _item('DJ', 1, 'Unidade', catalogItemId: 'cat-dj'),
      _package(
        'KIT ILUMINAÇÃO CÊNICA',
        1,
        [
          _component('PAR LED 18X15', 20),
        ],
        catalogItemId: 'cat-kit-iluminacao',
      ),
      _item('KIT PAINEL DE LED P3.9 2X3', 1, 'Unidade', catalogItemId: 'cat-painel'),
      _item('PRATICÁVEL', 4, 'Unidade', catalogItemId: 'cat-praticavel'),
      _item('PAR LED 18X15', 10, 'Unidade', catalogItemId: 'cat-par-led'),
      _package(
        'RIDER BANDA SIMPLIFICADO',
        1,
        [
          _component('MESA DM20 SOUNDKING', 1),
          _component('MONITOR 15A', 2),
          _component('SUBWOOFER 18X2', 4),
          _component('CABO XLR 10M', 10),
        ],
        catalogItemId: 'cat-rider',
      ),
      _item('STROOBO 1000w', 6, 'Unidade', catalogItemId: 'cat-stroobo'),
      _item('MOVING HEAD 9R', 6, 'Unidade', catalogItemId: 'cat-moving'),
    ],
    subtotalCents: 600000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 600000,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.approved,
        changedAt: created,
      ),
    ],
    createdAt: created,
    updatedAt: created,
  );
}

QuoteLineItem _item(
  String name,
  double quantity,
  String unit, {
  String? catalogItemId,
}) => QuoteLineItem(
  catalogItemId: catalogItemId,
  name: name,
  unit: unit,
  quantity: quantity,
  unitPriceCents: 1000,
  lineTotalCents: (quantity * 1000).round(),
);

QuoteLineItem _package(
  String name,
  double quantity,
  List<QuotePackageComponentSnapshot> components, {
  String? catalogItemId,
}) => QuoteLineItem(
  catalogItemId: catalogItemId,
  name: name,
  unit: 'Pacote',
  quantity: quantity,
  unitPriceCents: 1000,
  lineTotalCents: (quantity * 1000).round(),
  packageComponents: components,
);

QuotePackageComponentSnapshot _component(String name, double perPackage) =>
    QuotePackageComponentSnapshot(
      name: name,
      unit: 'Unidade',
      typeLabel: 'Equipamento',
      categoryLabel: 'Geral',
      quantityPerPackage: perPackage,
    );

AgentToolCall _call(String name, Map<String, Object?> args) =>
    AgentToolCall(id: 'c1', name: name, arguments: args);

AgentToolContext _ctx() =>
    AgentToolContext(session: AgentSession(), userText: 'itens do orçamento');

void main() {
  late AppDatabase database;
  late DriftQuoteRepository quotes;
  late ListQuoteEquipmentAgentTool tool;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    quotes = DriftQuoteRepository(database);
    tool = ListQuoteEquipmentAgentTool(
      quotes,
      DriftQuoteEquipmentRepository(database),
      DriftEquipmentRepository(database),
    );
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'ORC com 8 itens reais: a tool devolve os 8 itens (antes devolvia 0)',
    () async {
      final persisted = await quotes.insert(_quoteWithRealItems());
      // A origem do bug: a alocação física de estoque fica vazia, então usá-la
      // como fonte do "orçamento" devolvia sempre zero.
      final allocation = await database.quoteEquipmentDao.getAllOrdered();
      expect(allocation, isEmpty, reason: 'quote_equipment deve estar vazia');

      // Sanidade: o grafo persistido carrega os itens do orçamento.
      final reloaded = await quotes.findById('quote-orc-0006');
      expect(reloaded!.items, hasLength(8));

      final result = await tool.handle(
        _call('list_quote_equipment', {'quoteNumber': persisted.number}),
        _ctx(),
      );

      expect(result.ok, isTrue);
      final data = result.data! as Map;
      expect(data['totalItems'], 8, reason: 'os 8 itens devem chegar ao modelo');

      final items = (data['items']! as List).cast<Map>();
      expect(
        items.map((i) => i['name']),
        containsAllInOrder([
          'DJ',
          'KIT ILUMINAÇÃO CÊNICA',
          'KIT PAINEL DE LED P3.9 2X3',
          'PRATICÁVEL',
          'PAR LED 18X15',
          'RIDER BANDA SIMPLIFICADO',
          'STROOBO 1000w',
          'MOVING HEAD 9R',
        ]),
      );
    },
  );

  test('pacotes preservam a estrutura: item direto x pacote x itens internos',
      () async {
    final persisted = await quotes.insert(_quoteWithRealItems());

    final result = await tool.handle(
      _call('list_quote_equipment', {'quoteNumber': persisted.number}),
      _ctx(),
    );
    final items = ((result.data! as Map)['items']! as List).cast<Map>();

    // Item direto: sem pacote, não tem `components`.
    final dj = items.firstWhere((i) => i['name'] == 'DJ');
    expect(dj['isPackage'], isFalse);
    expect(dj['quantity'], 1);
    expect(dj.containsKey('components'), isFalse);

    // Pacote: identificado como pacote e com os componentes internos.
    final kit = items.firstWhere((i) => i['name'] == 'KIT ILUMINAÇÃO CÊNICA');
    expect(kit['isPackage'], isTrue);
    expect(kit['quantity'], 1);
    expect(kit['unit'], 'Pacote');
    final kitComponents = (kit['components']! as List).cast<Map>();
    expect(kitComponents, hasLength(1));
    expect(kitComponents.single['name'], 'PAR LED 18X15');
    expect(kitComponents.single['quantityPerPackage'], 20);
    expect(kitComponents.single['totalQuantity'], 20);

    // Pacote com vários componentes: nada é achatado nem inventado.
    final rider = items.firstWhere((i) => i['name'] == 'RIDER BANDA SIMPLIFICADO');
    expect(rider['isPackage'], isTrue);
    final riderComponents = (rider['components']! as List).cast<Map>();
    expect(riderComponents.map((c) => c['name']), [
      'MESA DM20 SOUNDKING',
      'MONITOR 15A',
      'SUBWOOFER 18X2',
      'CABO XLR 10M',
    ]);
    expect(
      riderComponents.firstWhere((c) => c['name'] == 'SUBWOOFER 18X2')[
          'totalQuantity'],
      4,
    );
  });

  test('sem itens comerciais, mantém o fallback de alocação (não inventa)', () async {
    // Orçamento legado sem itens comerciais: continua respondendo pelo que tem.
    final legacy = _quoteWithRealItems().copyWith(items: const []);
    final persisted = await quotes.insert(legacy);

    final result = await tool.handle(
      _call('list_quote_equipment', {'quoteNumber': persisted.number}),
      _ctx(),
    );

    expect(result.ok, isTrue);
    expect((result.data! as Map)['totalItems'], 0);
  });
}
