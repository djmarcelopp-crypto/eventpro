import 'package:eventpro/features/assistant/models/assistant_entity.dart';
import 'package:eventpro/features/assistant/models/assistant_entity_type.dart';
import 'package:eventpro/features/assistant/models/assistant_input_origin.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/models/assistant_parse_result.dart';
import 'package:eventpro/features/assistant/models/assistant_provenance.dart';
import 'package:eventpro/features/assistant/models/assistant_request.dart';
import 'package:eventpro/features/assistant/services/local_assistant_intent_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalAssistantIntentClassifier', () {
    final classifier = LocalAssistantIntentClassifier();
    final now = DateTime(2026, 7, 18);

    AssistantRequest req(String text) => AssistantRequest(
      id: 'r1',
      rawText: text,
      locale: 'pt_BR',
      timezone: 'America/Sao_Paulo',
      timestamp: now,
      origin: AssistantInputOrigin.pastedText,
    );

    test('classifies availability schedule client and update intents', () {
      // C5.11 — equipment availability is a stock read, not the generic
      // checkAvailability intent.
      expect(
        classifier
            .classify(
              request: req('Tem equipamento disponível dia 18?'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.equipmentRead,
      );
      expect(
        classifier
            .classify(
              request: req('Como está minha agenda no sábado?'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.checkSchedule,
      );
      expect(
        classifier
            .classify(
              request: req('Procure o cliente João'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.searchClient,
      );
      expect(
        classifier
            .classify(
              request: req('Altere o horário do evento da Maria'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.updateEvent,
      );
    });

    test('quote cue beats implicit createEvent', () {
      final intents = classifier.classify(
        request: req('Quero um orçamento para casamento'),
        parseResult: const AssistantParseResult(
          entities: [
            AssistantEntity(
              type: AssistantEntityType.eventType,
              rawValue: 'casamento',
              provenance: AssistantProvenance.extracted,
            ),
          ],
        ),
      );
      expect(intents.first.type, AssistantIntentType.createQuote);
    });

    test('implicit event description yields createQuote with alternative', () {
      final intents = classifier.classify(
        request: req('Casamento para 300 pessoas com som'),
        parseResult: const AssistantParseResult(
          entities: [
            AssistantEntity(
              type: AssistantEntityType.eventType,
              rawValue: 'casamento',
              provenance: AssistantProvenance.extracted,
            ),
            AssistantEntity(
              type: AssistantEntityType.service,
              rawValue: 'som',
              provenance: AssistantProvenance.extracted,
            ),
          ],
        ),
      );
      expect(intents.first.type, AssistantIntentType.createQuote);
      expect(
        intents.any((i) => i.type == AssistantIntentType.createEvent),
        isTrue,
      );
    });

    test('irrelevant text becomes unknown', () {
      final intents = classifier.classify(
        request: req('Bom dia, tudo bem?'),
        parseResult: const AssistantParseResult(entities: []),
      );
      expect(intents.first.type, AssistantIntentType.unknown);
    });

    test('RC-FIX-003 smoke summary by public number is readQuote', () {
      final intents = classifier.classify(
        request: req('Mostre um resumo do orçamento ORC-2026-0001'),
        parseResult: const AssistantParseResult(entities: []),
      );
      expect(intents, hasLength(1));
      expect(intents.first.type, AssistantIntentType.readQuote);
      expect(intents.first.confidence.score, greaterThanOrEqualTo(0.95));
    });

    test(
      'RC-FIX-003 status / bare ORC / lowercase / invalid ORC are readQuote',
      () {
        expect(
          classifier
              .classify(
                request: req('status do orçamento ORC-2026-0001'),
                parseResult: const AssistantParseResult(entities: []),
              )
              .first
              .type,
          AssistantIntentType.readQuote,
        );
        expect(
          classifier
              .classify(
                request: req('orçamento ORC-2026-0001'),
                parseResult: const AssistantParseResult(entities: []),
              )
              .first
              .type,
          AssistantIntentType.readQuote,
        );
        expect(
          classifier
              .classify(
                request: req('mostre o orçamento orc-2026-0001'),
                parseResult: const AssistantParseResult(entities: []),
              )
              .first
              .type,
          AssistantIntentType.readQuote,
        );
        expect(
          classifier
              .classify(
                request: req('Mostre o orçamento ORC-26-1'),
                parseResult: const AssistantParseResult(entities: []),
              )
              .first
              .type,
          AssistantIntentType.readQuote,
        );
      },
    );

    test('RC-FIX-003 explicit create beats ORC token', () {
      expect(
        classifier
            .classify(
              request: req('Criar orçamento para festa ORC-2026-0001'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.createQuote,
      );
      expect(
        classifier
            .classify(
              request: req('gerar orçamento ORC-2026-0001'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.createQuote,
      );
      expect(
        classifier
            .classify(
              request: req('novo orçamento para casamento'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.createQuote,
      );
    });

    test('RC-FIX-003 aggregate listing without number is not readQuote', () {
      expect(
        classifier
            .classify(
              request: req('Liste os orçamentos recentes'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        isNot(AssistantIntentType.readQuote),
      );
      expect(
        classifier
            .classify(
              request: req('Quantos orçamentos abertos?'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        isNot(AssistantIntentType.readQuote),
      );
    });

    test('spoken/spaced public number resolves to readQuote', () {
      expect(
        classifier
            .classify(
              request: req('Mostre o orçamento 2026 0001'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.readQuote,
      );
      expect(
        classifier
            .classify(
              request: req('status do orc 2026 0001'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.readQuote,
      );
    });

    test('ambiguous or orphan second pair still soft-readQuotes', () {
      expect(
        classifier
            .classify(
              request: req('orçamento 2026 0001 e 2026 0002'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.readQuote,
      );
      expect(
        classifier
            .classify(
              request: req('Compare ORC-2026-0001 e ORC-2026-0002'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.readQuote,
      );
    });

    test('explicit create beats spoken ORC number', () {
      expect(
        classifier
            .classify(
              request: req('Criar orçamento 2026 0001 para festa'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.createQuote,
      );
    });

    test('invalid spoken trail still soft-readQuotes (no invent)', () {
      for (final text in [
        'Mostre ORC 2026 0001ABC',
        'Mostre ORC 2026 0001-9',
        'Mostre ORC 2026 0001 9',
        'Mostre ORC 2026 00012',
      ]) {
        expect(
          classifier
              .classify(
                request: req(text),
                parseResult: const AssistantParseResult(entities: []),
              )
              .first
              .type,
          AssistantIntentType.readQuote,
          reason: text,
        );
      }
    });

    test('spoken with punctuation still readQuotes', () {
      expect(
        classifier
            .classify(
              request: req('Mostre ORC 2026 0001, confirme'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.readQuote,
      );
    });

    test('C5.9 quote read vs create — leitura vira quoteStatusRead', () {
      for (final text in [
        'Tenho algum orçamento pendente?',
        'Quais orçamentos estão aguardando aprovação?',
        'Qual foi o último orçamento?',
        'Tem orçamento vencido?',
        'Quais orçamentos foram enviados?',
        'Qual orçamento está aprovado?',
        'Liste os orçamentos recentes',
        'Quantos orçamentos abertos?',
      ]) {
        expect(
          classifier
              .classify(
                request: req(text),
                parseResult: const AssistantParseResult(entities: []),
              )
              .first
              .type,
          AssistantIntentType.quoteStatusRead,
          reason: text,
        );
      }
    });

    test('C5.9 quote read vs create — escrita continua createQuote', () {
      for (final text in [
        'Crie um orçamento.',
        'Quero gerar um orçamento para o casamento.',
        'Criar orçamento para festa ORC-2026-0001',
        'novo orçamento para casamento',
      ]) {
        expect(
          classifier
              .classify(
                request: req(text),
                parseResult: const AssistantParseResult(entities: []),
              )
              .first
              .type,
          AssistantIntentType.createQuote,
          reason: text,
        );
      }
    });

    group('C5.11 classificação leitura × escrita de Estoque', () {
      test('leitura — agregação em manutenção', () {
        for (final text in [
          'Tem algum equipamento em manutenção?',
          'Quais equipamentos estão em manutenção?',
          'Quantos equipamentos estão em manutenção?',
        ]) {
          expect(
            classifier
                .classify(
                  request: req(text),
                  parseResult: const AssistantParseResult(entities: []),
                )
                .first
                .type,
            AssistantIntentType.equipmentRead,
            reason: text,
          );
        }
      });

      test('leitura — disponibilidade agregada e item específico', () {
        for (final text in [
          'Quais equipamentos estão disponíveis?',
          'Quais equipamentos estão indisponíveis?',
          'Quais equipamentos estão alugados?',
          'O QSC 12.2 está disponível?',
          'Esse equipamento está em manutenção?',
          'Quais equipamentos estão livres para o próximo evento?',
        ]) {
          expect(
            classifier
                .classify(
                  request: req(text),
                  parseResult: const AssistantParseResult(entities: []),
                )
                .first
                .type,
            AssistantIntentType.equipmentRead,
            reason: text,
          );
        }
      });

      test('escrita explícita nunca vira equipmentRead', () {
        for (final text in [
          'Coloca o QSC em manutenção.',
          'Marca esse equipamento como indisponível.',
          'Registra manutenção no equipamento.',
          'Baixa esse equipamento do estoque.',
          'Reserva o QSC para sábado.',
        ]) {
          final types = classifier
              .classify(
                request: req(text),
                parseResult: const AssistantParseResult(entities: []),
              )
              .map((i) => i.type)
              .toList();
          expect(
            types,
            isNot(contains(AssistantIntentType.equipmentRead)),
            reason: text,
          );
        }
      });

      test('perguntas de Agenda/Cliente/casuais não viram equipmentRead', () {
        for (final text in [
          'Bom dia.',
          'Tenho evento amanhã?',
          'Quem é Ana Souza?',
          'Como está minha agenda no sábado?',
        ]) {
          final types = classifier
              .classify(
                request: req(text),
                parseResult: const AssistantParseResult(entities: []),
              )
              .map((i) => i.type)
              .toList();
          expect(
            types,
            isNot(contains(AssistantIntentType.equipmentRead)),
            reason: text,
          );
        }
      });
    });

    group('CP-4 classificação leitura × escrita de Contratos', () {
      List<AssistantIntentType> typesFor(String text) => classifier
          .classify(
            request: req(text),
            parseResult: const AssistantParseResult(entities: []),
          )
          .map((i) => i.type)
          .toList();

      test('leitura — pergunta sobre contrato vira contractRead', () {
        for (final text in [
          'Como está o contrato do Rancho?',
          'Qual o status do contrato CTR-2026-0001?',
          'Meus contratos',
          'Quantos contratos eu tenho?',
          'O contrato já foi assinado?',
          'Quando vence o contrato do Rancho?',
          'Me mostra o contrato CTR-2026-0001',
        ]) {
          expect(
            typesFor(text).first,
            AssistantIntentType.contractRead,
            reason: text,
          );
        }
      });

      test('CP-4 escrita/destrutivo nunca vira contractRead', () {
        for (final text in [
          'Gera o contrato do Rancho.',
          'Cria um contrato novo.',
          'Cancela o contrato do Rancho.',
          'Aprova o contrato do Rancho.',
          'Assinar o contrato agora.',
          'Edita o contrato do Rancho.',
          'Excluir o contrato do Rancho.',
        ]) {
          expect(
            typesFor(text),
            isNot(contains(AssistantIntentType.contractRead)),
            reason: text,
          );
        }
      });

      test('CP-4 leitura de contrato não vira intenção de escrita', () {
        for (final text in [
          'Como está o contrato do Rancho?',
          'Qual o status do contrato CTR-2026-0001?',
        ]) {
          final types = typesFor(text);
          expect(types, isNot(contains(AssistantIntentType.createEvent)));
          expect(types, isNot(contains(AssistantIntentType.createQuote)));
          expect(types, isNot(contains(AssistantIntentType.updateEvent)));
          expect(types, contains(AssistantIntentType.contractRead));
        }
      });

      test('perguntas de outros módulos não viram contractRead', () {
        for (final text in [
          'Bom dia.',
          'Como está minha agenda no sábado?',
          'Tenho evento amanhã?',
          'Quais equipamentos estão disponíveis?',
          'Tenho algum orçamento aberto?',
        ]) {
          expect(
            typesFor(text),
            isNot(contains(AssistantIntentType.contractRead)),
            reason: text,
          );
        }
      });
    });

    group('CP-5 classificação leitura × escrita de Operações e Logística', () {
      List<AssistantIntentType> typesFor(String text) => classifier
          .classify(
            request: req(text),
            parseResult: const AssistantParseResult(entities: []),
          )
          .map((i) => i.type)
          .toList();

      test('CP-5 leitura — pergunta sobre lotes vira operationalLotRead', () {
        for (final text in [
          'Quais lotes estão em preparação?',
          'Como está o lote do Rancho?',
          'Qual o status do lote LOT-2026-0001?',
          'Me mostra os lotes finalizados',
          'Quantos lotes eu tenho?',
          'Tem algum lote em conferência de retorno?',
        ]) {
          expect(
            typesFor(text).first,
            AssistantIntentType.operationalLotRead,
            reason: text,
          );
        }
      });

      test('CP-5 escrita de lote nunca vira operationalLotRead', () {
        for (final text in [
          'Criar um lote para o Rancho.',
          'Avançar o lote para preparação.',
          'Registrar a saída do lote.',
          'Finalizar o lote.',
          'Cancelar o lote.',
          'Excluir o lote.',
          'Mover para conferência de retorno.',
        ]) {
          expect(
            typesFor(text),
            isNot(contains(AssistantIntentType.operationalLotRead)),
            reason: text,
          );
        }
      });

      test('CP-5 leitura — pergunta sobre frota vira vehicleRead', () {
        for (final text in [
          'Quais veículos estão disponíveis?',
          'Minha frota está disponível?',
          'Como está minha frota?',
          'Me mostra os veículos em manutenção',
          'Quantos veículos eu tenho?',
          'Qual a capacidade do caminhão?',
          'Me mostra o veículo de placa ABC-1234',
        ]) {
          expect(
            typesFor(text).first,
            AssistantIntentType.vehicleRead,
            reason: text,
          );
        }
      });

      test('CP-5 escrita de frota nunca vira vehicleRead', () {
        for (final text in [
          'Cadastrar um veículo novo.',
          'Colocar o caminhão em manutenção.',
          'Mudar o status da van.',
          'Vincular o veículo ao orçamento.',
          'Editar a frota.',
          'Excluir o caminhão.',
          'Tirar o veículo da manutenção.',
        ]) {
          expect(
            typesFor(text),
            isNot(contains(AssistantIntentType.vehicleRead)),
            reason: text,
          );
        }
      });

      test('CP-5 disponibilidade de frota não é lida como estoque', () {
        for (final text in [
          'Quais veículos estão disponíveis?',
          'Minha frota está disponível?',
        ]) {
          expect(
            typesFor(text),
            isNot(contains(AssistantIntentType.equipmentRead)),
            reason: text,
          );
        }
      });

      test('CP-5 "placa de som" não é frota', () {
        expect(
          typesFor('Tem placa de som disponível?'),
          isNot(contains(AssistantIntentType.vehicleRead)),
        );
      });

      test('CP-5 leitura de lote/frota não vira intenção de escrita', () {
        for (final text in [
          'Quais lotes estão em preparação?',
          'Como está minha frota?',
        ]) {
          final types = typesFor(text);
          expect(types, isNot(contains(AssistantIntentType.createEvent)));
          expect(types, isNot(contains(AssistantIntentType.createQuote)));
          expect(types, isNot(contains(AssistantIntentType.updateEvent)));
        }
      });

      test('CP-5 perguntas de outros módulos não viram lote nem frota', () {
        for (final text in [
          'Bom dia.',
          'Como está minha agenda no sábado?',
          'Quais equipamentos estão disponíveis?',
          'Como está o contrato do Rancho?',
          'Tenho algum orçamento aberto?',
        ]) {
          expect(
            typesFor(text),
            isNot(contains(AssistantIntentType.operationalLotRead)),
            reason: text,
          );
          expect(
            typesFor(text),
            isNot(contains(AssistantIntentType.vehicleRead)),
            reason: text,
          );
        }
      });
    });
  });
}
