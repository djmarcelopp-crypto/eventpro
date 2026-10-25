import 'package:eventpro/features/assistant/domain/play_module_query/play_module.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/tool_registry.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-1 — o fallback do DJ PRO AI.
///
/// A regra central do checkpoint: o DJ nunca diz que a informação não existe
/// quando existe uma capability capaz de atender ao turno. Quando não existe,
/// ele diz o que **consegue** fazer agora — a frase vem das ferramentas
/// habilitadas, não de um texto fixo.
void main() {
  const fallback = PlayConversationalFallback();
  final caps = AssistantCapabilities.localPlayUi();
  final capsWithWrite = caps.copyWith(canExecuteCreateEvent: true);

  String say(String text, [AssistantCapabilities? c]) =>
      fallback.compose(capabilities: c ?? caps, sourceText: text);

  group('CP-1 fallback — nunca nega uma capability existente', () {
    test('turno de agenda não recebe o texto genérico', () {
      final text = say('como está minha agenda amanhã?');

      expect(text, isNot(contains('Ainda não tenho essa informação')));
      expect(text, contains('consigo'));
      expect(text, contains('sua agenda'));
    });

    test('turno de orçamento não recebe o texto genérico', () {
      final text = say('tenho algum orçamento aberto?');

      expect(text, isNot(contains('Ainda não tenho essa informação')));
    });

    test('turno de estoque não recebe o texto genérico', () {
      final text = say('o qsc está disponível?');

      expect(text, isNot(contains('Ainda não tenho essa informação')));
    });

    test('o texto genérico antigo não é mais produzido por nenhum caminho', () {
      const turns = [
        '',
        'como está minha agenda amanhã?',
        'como está o meu financeiro?',
        'quanto tenho para receber?',
        'e a equipe?',
        'kkkk',
        'me fala sobre isso',
        'preciso de ajuda',
      ];
      for (final turn in turns) {
        expect(
          say(turn),
          isNot(contains('Ainda não tenho essa informação por aqui')),
          reason: 'turno: $turn',
        );
      }
    });
  });

  group('CP-1 fallback — informa o que consegue fazer', () {
    test('lista as capacidades reais de leitura', () {
      final text = say('me fala sobre isso');

      expect(text, contains('consultar sua agenda'));
      expect(text, contains('seus orçamentos'));
      expect(text, contains('seus clientes'));
      expect(text, contains('seu estoque'));
      expect(text, contains('seus contratos'));
    });

    test('a frase acompanha as capabilities: desligado não é prometido', () {
      const onlyAgenda = AssistantCapabilities(
        canExecuteStructuredAgendaRead: true,
      );

      final text = fallback.compose(
        capabilities: onlyAgenda,
        sourceText: 'me fala sobre isso',
      );

      expect(text, contains('consultar sua agenda'));
      expect(text, isNot(contains('orçamentos')));
      expect(text, isNot(contains('estoque')));
    });

    test('sem nenhuma capability, não promete nada', () {
      final text = fallback.compose(
        capabilities: const AssistantCapabilities(),
        sourceText: 'me fala sobre isso',
      );

      expect(text, isNot(contains('consultar')));
      expect(text, isNot(contains('Posso')));
    });

    test('escrita aparece separada e condicionada à confirmação', () {
      final text = say('me fala sobre isso', capsWithWrite);

      expect(text, contains('com sua confirmação'));
      expect(text, contains('criar um compromisso'));
      // A confirmação aparece uma vez só, sem repetir dentro da frase.
      expect('confirmação'.allMatches(text).length, 1);
    });

    test('sem escrita habilitada, não menciona criação', () {
      expect(say('me fala sobre isso'), isNot(contains('confirmação')));
    });

    test('escrita-only build ainda oferece algo', () {
      const writeOnly = AssistantCapabilities(canExecuteCreateEvent: true);
      final text = fallback.compose(
        capabilities: writeOnly,
        sourceText: 'me fala sobre isso',
      );

      expect(text, contains('confirmação'));
      expect(text, isNotEmpty);
    });
  });

  group('CP-1 fallback — módulo não conectado', () {
    test('financeiro é nomeado como não conectado, não como inexistente', () {
      final text = say('como está o meu financeiro?');

      expect(text, contains('Financeiro'));
      expect(
        text,
        contains(
          PlayToolRegistry.disconnectedSentence(PlayModule.financialEntry),
        ),
      );
      // E ainda entrega o que dá para fazer agora.
      expect(text, contains('consultar sua agenda'));
    });

    test('recebíveis seguem o mesmo caminho', () {
      final text = say('quanto tenho para receber?');

      expect(text, contains('Financeiro'));
      expect(text, contains('consultar'));
    });

    test('CP-4 contrato deixou de ser "não conectado"', () {
      final text = say('como está o contrato do Rancho?');

      // Contratos agora é um módulo conectado de verdade: o DJ diz que
      // consegue verificar, e nunca mais afirma que está desconectado.
      expect(text, contains('seus contratos'));
      expect(text, isNot(contains('ainda não está conectado')));
      expect(text, isNot(contains('Ainda não tenho essa informação')));
    });

    test('faturamento segue pendente', () {
      expect(say('emitiu a nota fiscal?'), contains('Faturamento'));
    });

    test('CP-5 operações e logística deixaram de ser "não conectado"', () {
      final lot = say('como está o lote de montagem?');
      expect(lot, contains('suas operações'));
      expect(lot, isNot(contains('ainda não está conectado')));
      expect(lot, isNot(contains('Ainda não tenho essa informação')));

      final fleet = say('qual veículo vai fazer o transporte?');
      expect(fleet, contains('sua logística'));
      expect(fleet, isNot(contains('ainda não está conectado')));
      expect(fleet, isNot(contains('Ainda não tenho essa informação')));
    });

    test('a equipe é declarada como não conectada', () {
      final text = say('quais equipes vão trabalhar?');

      expect(text, contains('Equipe'));
      expect(
        text,
        contains(PlayToolRegistry.disconnectedSentence(PlayModule.team)),
      );
    });
  });

  group('CP-1 fallback — contrato de forma', () {
    test('nenhuma frase do fallback vaza jargão interno', () {
      const proibidos = [
        'intent',
        'planner',
        'capability',
        'tool',
        'module',
        'erp',
        'blueprint',
        '=false',
        '=true',
        'fonte',
        'não está habilitado',
        'limitação',
      ];
      const turns = [
        '',
        'me fala sobre isso',
        'como está minha agenda amanhã?',
        'como está o meu financeiro?',
        'quais equipes vão trabalhar?',
        'kkkk',
      ];
      for (final turn in turns) {
        for (final c in [caps, capsWithWrite, const AssistantCapabilities()]) {
          final text = fallback.compose(capabilities: c, sourceText: turn);
          final folded = text.toLowerCase();
          for (final termo in proibidos) {
            expect(
              folded,
              isNot(contains(termo)),
              reason: 'jargão "$termo" — turno "$turn": $text',
            );
          }
        }
      }
    });

    test('o fallback é reconhecível pelas âncoras', () {
      expect(
        PlayConversationalFallback.isFallback(say('me fala sobre isso')),
        isTrue,
      );
      expect(
        PlayConversationalFallback.isFallback(
          say('como está o meu financeiro?'),
        ),
        isTrue,
      );
      expect(
        PlayConversationalFallback.isFallback('Sua agenda está livre hoje.'),
        isFalse,
      );
      expect(PlayConversationalFallback.isFallback(''), isFalse);
    });

    test('o fallback nunca afirma ter executado algo', () {
      const turns = [
        'me fala sobre isso',
        'como está o meu financeiro?',
        'kkkk',
      ];
      for (final turn in turns) {
        final folded = say(turn).toLowerCase();
        expect(folded, isNot(contains('criei')));
        expect(folded, isNot(contains('gravei')));
        expect(folded, isNot(contains('alterei')));
        expect(folded, isNot(contains('executado')));
      }
    });
  });

  group('CP-1 — o anunciado corresponde exatamente ao registry', () {
    const registry = PlayToolRegistry();

    /// Configurações reais de produto, não só a cheia e a vazia.
    final configs = <String, AssistantCapabilities>{
      'nada ligado': const AssistantCapabilities(),
      'só agenda': const AssistantCapabilities(
        canExecuteStructuredAgendaRead: true,
      ),
      'agenda + orçamento': const AssistantCapabilities(
        canExecuteStructuredAgendaRead: true,
        canExecuteStructuredQuoteRead: true,
      ),
      'sem estoque': caps.copyWith(canExecuteStructuredEquipmentRead: false),
      'com escrita': capsWithWrite,
      'tudo': caps,
    };

    test('nunca anuncia módulo que não está habilitado — e vice-versa', () {
      configs.forEach((nome, c) {
        final anunciado = registry.readAbilitiesSentence(c);
        final habilitados = registry
            .enabledFor(c)
            .where((t) => !t.kind.isWrite)
            .map((t) => t.module)
            .toSet();

        for (final module in PlayModule.values) {
          final frase = PlayToolRegistry.moduleObjectPhrase(module);
          expect(
            anunciado.contains(frase),
            habilitados.contains(module),
            reason:
                'config "$nome": módulo ${module.name} — anunciado='
                '${anunciado.contains(frase)}, habilitado='
                '${habilitados.contains(module)} | "$anunciado"',
          );
        }
      });
    });

    test('módulo ainda não conectado nunca é anunciado como consultável', () {
      // Palavras que só apareceriam se um módulo pendente fosse prometido.
      // CP-4: "contratos" saiu desta lista — o módulo está conectado de verdade.
      // CP-5: "operações" e "logística" também saíram, pelo mesmo motivo.
      // OMO-1: "catálogo" saiu — existe `search_catalog` com preço real.
      const proibidas = [
        'financeiro',
        'faturamento',
        'nota fiscal',
        'equipe',
      ];
      configs.forEach((nome, c) {
        final anunciado = registry.readAbilitiesSentence(c).toLowerCase();
        for (final palavra in proibidas) {
          expect(
            anunciado,
            isNot(contains(palavra)),
            reason: 'config "$nome" prometeu "$palavra": $anunciado',
          );
        }
      });
    });

    test('o registry não declara ferramenta sem caminho real', () {
      // Invariante do checkpoint: tool no catálogo ⇒ existe módulo de negócio
      // por trás. Se alguém adicionar Financeiro ao catálogo antes de conectá-lo,
      // este teste falha.
      const conectados = {
        PlayModule.agenda,
        PlayModule.quote,
        PlayModule.client,
        PlayModule.equipment,
        PlayModule.contract,
        PlayModule.operationalLot,
        PlayModule.vehicle,
        // OMO-1 — catálogo tem `search_catalog` lendo preço real.
        PlayModule.catalog,
      };
      for (final tool in PlayToolRegistry.tools) {
        expect(
          conectados,
          contains(tool.module),
          reason: '${tool.id} aponta para módulo não conectado',
        );
      }
    });

    test('todo módulo pendente está fora do catálogo', () {
      final noCatalogo = PlayToolRegistry.tools.map((t) => t.module).toSet();
      for (final module in PlayToolRegistry.pendingTopics.keys) {
        expect(
          noCatalogo,
          isNot(contains(module)),
          reason: '${module.name} está pendente e não pode estar no catálogo',
        );
      }
    });
  });
}
