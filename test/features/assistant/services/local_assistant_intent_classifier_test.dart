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
      expect(
        classifier
            .classify(
              request: req('Tem equipamento disponível dia 18?'),
              parseResult: const AssistantParseResult(entities: []),
            )
            .first
            .type,
        AssistantIntentType.checkAvailability,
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

    test('RC-FIX-003 status / bare ORC / lowercase / invalid ORC are readQuote', () {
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
    });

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
  });
}
