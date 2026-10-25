import 'package:eventpro/features/assistant/domain/play_module_query/play_module.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/tool_registry.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-1 — catálogo real de capacidades do DJ PRO AI.
///
/// O que precisa ser garantido: o catálogo é puro dado (não executa nada),
/// declara só o que existe de verdade, e a frase de capacidades acompanha as
/// capabilities ligadas — nunca promete o que está desligado.
void main() {
  const registry = PlayToolRegistry();

  group('CP-1 PlayToolRegistry — catálogo', () {
    test('declara as ferramentas que têm caminho real hoje', () {
      final ids = PlayToolRegistry.tools.map((t) => t.id).toSet();

      expect(ids, contains('agenda.queryAgenda'));
      expect(ids, contains('agenda.checkAvailability'));
      expect(ids, contains('agenda.createEvent'));
      expect(ids, contains('quote.searchQuotes'));
      expect(ids, contains('quote.getQuote'));
      expect(ids, contains('client.searchClient'));
      expect(ids, contains('equipment.queryInventory'));
      expect(ids, contains('contract.searchContracts'));
      expect(ids, contains('operations.searchLots'));
      expect(ids, contains('operations.getLot'));
      expect(ids, contains('logistics.searchVehicles'));
      expect(ids, contains('logistics.getVehicle'));
    });

    test('não declara ferramenta de módulo ainda não conectado', () {
      final modules = PlayToolRegistry.tools.map((t) => t.module).toSet();

      expect(modules, isNot(contains(PlayModule.financialEntry)));
      expect(modules, isNot(contains(PlayModule.invoice)));
      expect(modules, isNot(contains(PlayModule.team)));
      // ...mas o produto sabe que existem, para poder dizer que não estão
      // conectados em vez de fingir que o dado não existe.
      expect(
        registry.matchPendingTopic('como está meu financeiro?'),
        PlayModule.financialEntry,
      );
    });

    test('OMO-1 declara Catálogo (preço unitário) e o retira dos pendentes',
        () {
      final modules = PlayToolRegistry.tools.map((t) => t.module).toSet();
      final ids = PlayToolRegistry.tools.map((t) => t.id).toSet();

      // O catálogo é a única fonte de preço unitário do ERP: o estoque guarda
      // disponibilidade, nunca preço. Sem ele o agente gravava R$ 0,00.
      expect(modules, contains(PlayModule.catalog));
      expect(ids, contains('catalog.searchCatalog'));

      // Um módulo vive de um lado só: conectado ou pendente.
      expect(
        PlayToolRegistry.pendingTopics.containsKey(PlayModule.catalog),
        isFalse,
      );
      expect(
        registry.matchPendingTopic('como está meu catálogo?'),
        isNull,
      );

      // Somente leitura — o assistente nunca cadastra nem altera item.
      for (final tool in PlayToolRegistry.tools.where(
        (t) => t.module == PlayModule.catalog,
      )) {
        expect(tool.kind.isWrite, isFalse, reason: '${tool.id} não pode escrever');
      }
    });

    test('CP-4 declara Contratos e o retira dos pendentes', () {
      final modules = PlayToolRegistry.tools.map((t) => t.module).toSet();
      final ids = PlayToolRegistry.tools.map((t) => t.id).toSet();

      // Agora conectado: existe tool de leitura real por trás.
      expect(modules, contains(PlayModule.contract));
      expect(ids, contains('contract.searchContracts'));
      expect(ids, contains('contract.getContract'));

      // Um módulo vive de um lado só: conectado ou pendente.
      expect(
        PlayToolRegistry.pendingTopics.containsKey(PlayModule.contract),
        isFalse,
      );
      expect(
        registry.matchPendingTopic('como está o contrato do Rancho?'),
        isNull,
      );
    });

    test('CP-5 declara Operações e Logística e as retira dos pendentes', () {
      final modules = PlayToolRegistry.tools.map((t) => t.module).toSet();
      final ids = PlayToolRegistry.tools.map((t) => t.id).toSet();

      // Agora conectados: existem tools de leitura real por trás.
      expect(modules, contains(PlayModule.operationalLot));
      expect(modules, contains(PlayModule.vehicle));
      expect(ids, contains('operations.searchLots'));
      expect(ids, contains('operations.getLot'));
      expect(ids, contains('logistics.searchVehicles'));
      expect(ids, contains('logistics.getVehicle'));

      // Um módulo vive de um lado só: conectado ou pendente.
      expect(
        PlayToolRegistry.pendingTopics.containsKey(PlayModule.operationalLot),
        isFalse,
      );
      expect(
        PlayToolRegistry.pendingTopics.containsKey(PlayModule.vehicle),
        isFalse,
      );
      expect(registry.matchPendingTopic('como está o lote de montagem?'), isNull);
      expect(
        registry.matchPendingTopic('qual veículo vai fazer o transporte?'),
        isNull,
      );

      // Somente leitura: nenhuma tool de escrita foi criada para esses módulos.
      for (final tool in PlayToolRegistry.tools.where(
        (t) => t.module == PlayModule.operationalLot ||
            t.module == PlayModule.vehicle,
      )) {
        expect(tool.kind.isWrite, isFalse, reason: '${tool.id} não pode escrever');
      }
    });

    test('ids são únicos e o wireName é snake_case estável', () {
      final ids = PlayToolRegistry.tools.map((t) => t.id).toList();
      final wires = PlayToolRegistry.tools.map((t) => t.wireName).toList();

      expect(ids.toSet().length, ids.length);
      expect(wires.toSet().length, wires.length);
      for (final wire in wires) {
        expect(
          RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(wire),
          isTrue,
          reason: 'wireName inválido: $wire',
        );
      }
    });

    test('as escritas são exatamente as operações declaradas (FASE 3)', () {
      final writes = PlayToolRegistry.tools
          .where((t) => t.kind.isWrite)
          .toList();

      expect(writes.map((t) => t.id), [
        'agenda.createEvent',
        'client.createClient',
        'client.updateClient',
        'equipment.updateEquipment',
        'quote.createQuote',
        // IMG-1 — geração de imagem passa pelo mesmo ritual das escritas (o
        // custo é confirmado antes), mas o ERP não é tocado: o handler é o único
        // write cujo resultado sai com `mutatesErp: false`.
        'visual.generateImage',
      ]);
      // Contratos, Operações e Logística continuam sem escrita.
      for (final tool in PlayToolRegistry.tools.where(
        (t) =>
            t.module == PlayModule.contract ||
            t.module == PlayModule.operationalLot ||
            t.module == PlayModule.vehicle,
      )) {
        expect(tool.kind.isWrite, isFalse, reason: '${tool.id} não pode escrever');
      }
    });

    test('todo read declara parâmetros serializáveis', () {
      for (final tool in PlayToolRegistry.tools) {
        expect(
          tool.parameters,
          isNotEmpty,
          reason: '${tool.id} sem schema para a fase de tool calling',
        );
        expect(
          tool.description,
          isNotEmpty,
          reason: '${tool.id} sem descrição',
        );
      }
    });

    test('snapshot determinístico tem ordem de chaves estável', () {
      final first = registry.toDeterministicMap();
      final second = const PlayToolRegistry().toDeterministicMap();

      expect(first.toString(), second.toString());
      final tool = (first['tools']! as List).first as Map<String, Object?>;
      expect(tool.keys.toList(), [
        'id',
        'wireName',
        'module',
        'kind',
        'capability',
        'abilityPhrase',
        'keywords',
        'parameters',
        'description',
      ]);
    });
  });

  group('CP-1 PlayToolRegistry — capabilities reais', () {
    final fullCaps = AssistantCapabilities.localPlayUi();

    test('enabledFor acompanha as flags das capabilities', () {
      final enabled = registry.enabledFor(fullCaps).map((t) => t.id).toSet();
      expect(enabled, contains('agenda.queryAgenda'));
      expect(enabled, contains('quote.searchQuotes'));
      expect(enabled, contains('client.searchClient'));
      expect(enabled, contains('equipment.queryInventory'));
      // localPlayUi não liga a escrita por padrão.
      expect(enabled, isNot(contains('agenda.createEvent')));

      final withWrite = fullCaps.copyWith(canExecuteCreateEvent: true);
      expect(
        registry.enabledFor(withWrite).map((t) => t.id),
        contains('agenda.createEvent'),
      );
    });

    test('capabilities desligadas removem a promessa da frase', () {
      const off = AssistantCapabilities();

      expect(registry.enabledFor(off), isEmpty);
      expect(registry.readAbilitiesSentence(off), isEmpty);
      expect(registry.writeAbilities(off), isEmpty);
    });

    test('frase de leitura agrupa por módulo, sem repetir verbo', () {
      final sentence = registry.readAbilitiesSentence(fullCaps);

      expect(
        sentence,
        'consultar sua agenda, seus orçamentos, seus clientes, seu estoque, '
        'seu catálogo, seus contratos, suas operações e sua logística',
      );
      // Uma vez por módulo, mesmo havendo duas tools de agenda.
      expect('agenda'.allMatches(sentence).length, 1);
    });

    test('escrita só entra na frase quando habilitada', () {
      expect(registry.writeAbilities(fullCaps), isEmpty);

      final withWrite = fullCaps.copyWith(canExecuteCreateEvent: true);
      expect(registry.writeAbilities(withWrite), hasLength(1));
      expect(
        registry.writeAbilities(withWrite).single,
        'criar um compromisso na agenda',
      );
    });
  });

  group('CP-1 PlayToolRegistry — matching determinístico', () {
    test('reconhece a ferramenta pelo texto do turno', () {
      expect(
        registry.match('como está minha agenda amanhã?')?.tool.id,
        'agenda.queryAgenda',
      );
      expect(
        registry.match('tenho algum orçamento aberto?')?.tool.id,
        'quote.searchQuotes',
      );
      expect(
        registry.match('quais clientes eu tenho?')?.tool.id,
        'client.searchClient',
      );
      expect(
        registry.match('o qsc está disponível no estoque?')?.tool.id,
        'equipment.queryInventory',
      );
    });

    test('escolhe a ferramenta mais específica pelo número de acertos', () {
      // "posso marcar às 20h?" acerta checkAvailability, não queryAgenda.
      final match = registry.match('posso marcar joão às 20h?');
      expect(match, isNotNull);
      expect(match!.tool.id, 'agenda.checkAvailability');
    });

    test('não casa palavra por dentro de outra', () {
      // "quantos" não pode casar com "quanto tenho para receber".
      expect(registry.match('quanto tenho para receber?'), isNull);
      expect(registry.match('como está meu financeiro?'), isNull);
    });

    test('texto vazio ou irrelevante não casa', () {
      expect(registry.match(''), isNull);
      expect(registry.match('   '), isNull);
      expect(registry.match('kkkk'), isNull);
    });

    test('match é estável entre execuções', () {
      final a = registry.match('como está minha agenda amanhã?');
      final b = const PlayToolRegistry().match(
        'como está minha agenda amanhã?',
      );
      expect(
        a!.toDeterministicMap().toString(),
        b!.toDeterministicMap().toString(),
      );
    });
  });
}
