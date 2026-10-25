/// OMO-1 (correção) — prova de persistência REAL, sobre cópia descartável.
///
/// Os testes de unidade usam repositório fake. Este aqui usa a **mesma pilha de
/// persistência do aplicativo** (Drift + SQLite) para provar que os valores
/// chegam e voltam das tabelas `quotes` e `quote_line_items`:
///
/// 1. copia o banco isolado para um diretório temporário — **o original nunca é
///    aberto para escrita**;
/// 2. lê o `ORC-2026-0006` com a ferramenta real do Agent Core;
/// 3. monta o `create_quote` com os valores lidos e confirma;
/// 4. confere no banco o subtotal, o desconto e o total gravados.
///
/// Rodar:
///   flutter test test/features/quotes/assistant/quote_create_drift_persistence_test.dart
library;

import 'dart:io';

import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_equipment_repository.dart';
import 'package:eventpro/features/equipment/data/repositories/drift_quote_equipment_repository.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Banco isolado do build de homologação (`com.example.eventpro.pro109`).
/// Sobrescreva com `--dart-define=HOMOLOG_DB=/caminho/eventpro.sqlite`.
const String _sourceDbPath = String.fromEnvironment(
  'HOMOLOG_DB',
  defaultValue:
      '/Users/marcelodj/Library/Containers/com.example.eventpro.pro109/'
      'Data/Library/Application Support/com.example.eventpro.pro109/'
      'eventpro/db/eventpro.sqlite',
);

void main() {
  final source = File(_sourceDbPath);
  final skip = !source.existsSync()
      ? 'banco isolado não encontrado em $_sourceDbPath'
      : null;

  group('OMO-1 — persistência real (Drift) em cópia descartável', () {
    late Directory tempDir;
    late File workFile;
    late AppDatabase database;
    late DriftQuoteRepository repository;
    late ListQuoteEquipmentAgentTool readTool;
    late QuoteCreateWritePort port;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('oppro_omo1_');
      workFile = File('${tempDir.path}/eventpro.sqlite');
      // Cópia de trabalho: toda escrita acontece aqui, jamais no original.
      await source.copy(workFile.path);

      database = AppDatabase.forTesting(workFile);
      repository = DriftQuoteRepository(database);
      readTool = ListQuoteEquipmentAgentTool(
        repository,
        DriftQuoteEquipmentRepository(database),
        DriftEquipmentRepository(database),
      );
      port = QuoteCreateWritePort(
        createDraft: QuoteDraftCreationService(repository).createDraft,
        readById: repository.findById,
        listAll: repository.listAll,
        clock: () => DateTime(2026, 10, 16, 12, 0),
      );
    });

    tearDown(() async {
      await database.close();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    test('ORC-2026-0006 tem os oito preços reais no banco', () async {
      final quote = (await repository.listAll())
          .firstWhere((q) => q.number == 'ORC-2026-0006');

      expect(quote.items, hasLength(8));
      expect(
        quote.items.map((item) => item.unitPriceCents).toList(),
        [40000, 100000, 190000, 20000, 5000, 300000, 10000, 10000],
      );
      expect(quote.subtotalCents, 880000);
      expect(quote.discountCents, 280000);
      expect(quote.totalCents, 600000);
    });

    test('recriar a partir da leitura grava 8 itens e R\$ 6.000,00', () async {
      // 1. Leitura real (a ferramenta que o DJ PRO AI usa).
      final read = await readTool.handle(
        AgentToolCall(
          id: 'c1',
          name: 'list_quote_equipment',
          arguments: const {'quoteNumber': 'ORC-2026-0006'},
        ),
        AgentToolContext(
          session: AgentSession(id: 's-omo1'),
          userText: 'reproduza o orçamento 006',
        ),
      );
      expect(read.ok, isTrue);
      final data = read.data! as Map<String, Object?>;
      final items = (data['items']! as List).cast<Map<String, Object?>>();
      expect(items, hasLength(8));

      // 2. Payload montado com o que foi lido — nenhum preço inventado.
      final payload = <String, Object?>{
        'clientDisplayName': 'Cliente Provisório',
        'clientType': 'individual',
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
      };

      final preparation = await port.prepare(payload);
      expect(preparation.canProceed, isTrue);

      final outcome = await port.execute(payload);
      expect(outcome.succeeded, isTrue);
      expect(outcome.verified, isTrue, reason: 'leitura de volta confirmada');

      // 3. Lido de volta do SQLite, não da memória. O id vem da leitura de
      // volta do próprio write (nunca inventado) — o banco de origem tem
      // outros orçamentos, então não dá para "pegar o primeiro diferente".
      final created = await repository.findById(outcome.recordId!);
      expect(created, isNotNull);

      expect(created!.items, hasLength(8));
      expect(
        created.items.map((item) => item.unitPriceCents).toList(),
        [40000, 100000, 190000, 20000, 5000, 300000, 10000, 10000],
      );
      expect(
        created.items.map((item) => item.lineTotalCents).toList(),
        [40000, 100000, 190000, 80000, 50000, 300000, 60000, 60000],
      );
      expect(created.subtotalCents, 880000);
      expect(created.discountCents, 280000);
      expect(created.freightCents, 0);
      expect(created.totalCents, 600000);

      // 4. O orçamento de origem segue intacto na cópia.
      final src = (await repository.listAll())
          .firstWhere((q) => q.number == 'ORC-2026-0006');
      expect(src.totalCents, 600000);
      expect(src.items, hasLength(8));
    });

    test('o original no container não é tocado (a cópia absorve tudo)', () async {
      final before = await source.lastModified();

      await readTool.handle(
        AgentToolCall(
          id: 'c1',
          name: 'list_quote_equipment',
          arguments: const {'quoteNumber': 'ORC-2026-0006'},
        ),
        AgentToolContext(
          session: AgentSession(id: 's-omo1'),
          userText: 'leitura',
        ),
      );
      await port.execute({
        'clientDisplayName': 'Cliente Provisório',
        'items': [
          {'name': 'DJ', 'unit': 'Unidade', 'quantity': 1,
            'unitPriceCents': 40000},
        ],
      });

      expect(
        await source.lastModified(),
        before,
        reason: 'o arquivo de origem não pode ser modificado',
      );
    });
  }, skip: skip);
}
