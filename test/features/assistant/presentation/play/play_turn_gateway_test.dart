import 'package:eventpro/features/assistant/domain/context_memory/context_memory.dart';
import 'package:eventpro/features/assistant/domain/operational_memory/operational_memory.dart';
import 'package:eventpro/features/assistant/domain/play_date_resolution/play_date_resolution.dart';
import 'package:eventpro/features/assistant/models/assistant_input_origin.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/models/assistant_parse_result.dart';
import 'package:eventpro/features/assistant/models/assistant_request.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/presentation/play/play_turn_gateway.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_intent_classifier.dart';
import 'package:flutter_test/flutter_test.dart';

/// CP-P2 — `PlayTurnGateway` é a **movimentação literal** da normalização,
/// classificação e gates de segurança que estavam embutidos em
/// `PlayLocalPipeline.process`.
///
/// Esta suíte prova a equivalência em duas frentes:
///
/// * **unidade** — cada gate decide exatamente o que decidia: quem bloqueia, com
///   qual texto, qual o texto efetivo do turno e qual o `primary` classificado;
/// * **pipeline** — o comportamento observável da ponta (resposta, ausência de
///   execução/ERP, ausência de consulta ao modelo) continua idêntico.
void main() {
  final now = DateTime.utc(2026, 8, 23, 12);

  const equipmentWriteReply =
      'Ainda não consigo alterar o estoque de equipamentos. '
      'Posso consultar status, manutenção, disponibilidade e quantidade, '
      'mas registrar manutenção, dar baixa ou reservar equipamentos ainda '
      'não está disponível nesta versão.';

  const denialReply = 'Entendido. Não vou executar essa consulta.';

  final fullCaps = AssistantCapabilities.localPlayUi();
  const readOnlyCaps = AssistantCapabilities(canPlayConversationalBase: true);

  LocalContextMemoryFacade contextMemory() =>
      LocalContextMemoryFacade(clock: () => now, canContextMemory: true);

  /// Gateway com memória operacional já contendo uma autorização pendente,
  /// montada pelo caminho determinístico real (`recordTurn`).
  ({PlayTurnGateway gateway, LocalOperationalConversationMemory memory})
  gatewayWithPendingAuthorization({required AssistantCapabilities caps}) {
    final memory = LocalOperationalConversationMemory();
    memory.recordTurn(
      rawText: 'quais equipamentos estão em manutenção?',
      intentTypeName: 'unknown',
      dateResolution: PlayDateResolution.none(),
      execution: null,
      conversation: ConversationContext(
        session: SessionContext(sessionId: 'play-test', updatedAt: now),
        history: const ContextHistory(),
      ),
      assistantText:
          'Se você me autorizar, posso consultar os equipamentos. '
          'Quer que eu faça essa consulta?',
      authorizationRequested: true,
    );
    return (
      gateway: PlayTurnGateway(
        capabilities: caps,
        operationalMemory: memory,
        contextMemory: contextMemory(),
        classifier: LocalAssistantIntentClassifier(),
      ),
      memory: memory,
    );
  }

  PlayTurnGateway plainGateway({AssistantCapabilities? caps}) =>
      PlayTurnGateway(
        capabilities: caps ?? fullCaps,
        operationalMemory: LocalOperationalConversationMemory(),
        contextMemory: contextMemory(),
        classifier: LocalAssistantIntentClassifier(),
      );

  group('CP-P2 — gateway: normalização', () {
    test('1 turno comum não é reescrito nem bloqueado', () {
      final decision = plainGateway().resolve(
        rawText: 'Como está minha agenda esta semana?',
        correlationId: 'play-1-1',
        now: now,
      );

      expect(decision.isBlocked, isFalse);
      expect(decision.turnText, 'Como está minha agenda esta semana?');
      expect(decision.resetOperationalMemory, isFalse);
      expect(decision.primary.type, isNot(AssistantIntentType.unknown));
    });

    test('2 "autorizado" reescreve o texto para a consulta pendente', () {
      final fixture = gatewayWithPendingAuthorization(caps: fullCaps);
      expect(
        fixture.memory.state.pendingAuthorization,
        isTrue,
        reason: 'fixture precisa de uma pendência real para valer como prova',
      );

      final decision = fixture.gateway.resolve(
        rawText: 'autorizado',
        correlationId: 'play-2-1',
        now: now,
      );

      expect(decision.isBlocked, isFalse);
      expect(
        decision.turnText,
        'quais equipamentos estão em manutenção?',
        reason: 'a normalização troca "autorizado" pela consulta pendente',
      );
      expect(fixture.memory.state.pendingAuthorization, isFalse);
    });

    test('3 negação de pendência bloqueia com a mensagem determinística', () {
      final fixture = gatewayWithPendingAuthorization(caps: fullCaps);

      final decision = fixture.gateway.resolve(
        rawText: 'não',
        correlationId: 'play-3-1',
        now: now,
      );

      expect(decision.isBlocked, isTrue);
      expect(decision.blockedReplyText, denialReply);
      expect(decision.turnText, 'não');
      expect(fixture.memory.state.pendingAuthorization, isFalse);
    });

    test(
      '4 correção explícita sinaliza reset e limpa a memória operacional',
      () {
        final fixture = gatewayWithPendingAuthorization(caps: fullCaps);
        expect(fixture.memory.state.currentModule, isNotNull);

        final decision = fixture.gateway.resolve(
          rawText: 'não, estou falando do outro evento',
          correlationId: 'play-4-1',
          now: now,
        );

        expect(decision.isBlocked, isFalse);
        expect(
          decision.resetOperationalMemory,
          isTrue,
          reason: 'o pipeline consome esta flag para não registrar o turno',
        );
        expect(fixture.memory.state.currentModule, isNull);
        expect(fixture.memory.state.pendingAuthorization, isFalse);
      },
    );

    test('5 capability desligada: a continuação não é resolvida', () {
      final fixture = gatewayWithPendingAuthorization(caps: readOnlyCaps);

      final decision = fixture.gateway.resolve(
        rawText: 'autorizado',
        correlationId: 'play-5-1',
        now: now,
      );

      expect(decision.isBlocked, isFalse);
      expect(
        decision.turnText,
        'autorizado',
        reason: 'sem a capability o bloco C5.10 inteiro é ignorado',
      );
      expect(decision.resetOperationalMemory, isFalse);
      expect(
        fixture.memory.state.pendingAuthorization,
        isTrue,
        reason: 'a pendência fica intacta — nada a resolveu',
      );
    });
  });

  group('CP-P2 — gateway: gates de segurança', () {
    test('6 equipment write é bloqueado com a mensagem determinística', () {
      final decision = plainGateway().resolve(
        rawText: 'dar baixa no equipamento',
        correlationId: 'play-6-1',
        now: now,
      );

      expect(decision.isBlocked, isTrue);
      expect(decision.blockedReplyText, equipmentWriteReply);
    });

    test('7 o gate de equipamentos não depende da capability de memória', () {
      final decision = plainGateway(caps: readOnlyCaps).resolve(
        rawText: 'dar baixa no equipamento',
        correlationId: 'play-7-1',
        now: now,
      );

      expect(decision.isBlocked, isTrue);
      expect(decision.blockedReplyText, equipmentWriteReply);
    });

    test('8 ordem dos gates: a negação vence o gate de equipamentos', () {
      final fixture = gatewayWithPendingAuthorization(caps: fullCaps);

      // Texto que satisfaz os DOIS gates: nega a pendência e pede uma baixa.
      final decision = fixture.gateway.resolve(
        rawText: 'não, não vou dar baixa no equipamento',
        correlationId: 'play-8-1',
        now: now,
      );

      expect(
        decision.blockedReplyText,
        denialReply,
        reason: 'o gate de negação vem antes do gate de equipamentos',
      );
    });

    test('9 um turno bloqueado nunca é marcado como leitura de orçamento', () {
      final decision = plainGateway().resolve(
        rawText: 'dar baixa no equipamento',
        correlationId: 'play-9-1',
        now: now,
      );

      expect(decision.isBlocked, isTrue);
      expect(decision.isReadQuote, isFalse);
    });
  });

  group('CP-P2 — gateway: classificação', () {
    test('10 o primary classificado é o mesmo do classificador real', () {
      const text = 'Como está minha agenda esta semana?';
      const correlationId = 'play-10-1';

      final decision = plainGateway().resolve(
        rawText: text,
        correlationId: correlationId,
        now: now,
      );

      final expected = LocalAssistantIntentClassifier()
          .classify(
            request: AssistantRequest(
              id: correlationId,
              rawText: text,
              locale: 'pt_BR',
              timezone: 'America/Campo_Grande',
              timestamp: now,
              origin: AssistantInputOrigin.typedText,
            ),
            parseResult: const AssistantParseResult(
              entities: [],
              normalizedText: text,
            ),
          )
          .first;

      expect(decision.primary.type, expected.type);
      expect(decision.primary.confidence.score, expected.confidence.score);
    });

    test('11 leitura de orçamento por número marca isReadQuote', () {
      final decision = plainGateway().resolve(
        rawText: 'resumo do orçamento ORC-2026-0001',
        correlationId: 'play-11-1',
        now: now,
      );

      expect(decision.isBlocked, isFalse);
      expect(decision.primary.type, AssistantIntentType.readQuote);
      expect(decision.isReadQuote, isTrue);
    });

    test('12 turno comum não é leitura de orçamento', () {
      final decision = plainGateway().resolve(
        rawText: 'oi',
        correlationId: 'play-12-1',
        now: now,
      );

      expect(decision.isReadQuote, isFalse);
    });
  });

  group('CP-P2 — equivalência pela ponta (PlayLocalPipeline)', () {
    PlayLocalPipeline pipeline({LocalOperationalConversationMemory? memory}) =>
        PlayLocalPipeline(
          capabilities: fullCaps,
          operationalMemory: memory,
          clock: () => now,
        );

    test(
      '13 equipment write: resposta exata, sem execução e sem ERP',
      () async {
        final result = await pipeline().process('dar baixa no equipamento');

        expect(result.replyText, equipmentWriteReply);
        expect(result.altersErp, isFalse);
        expect(result.executes, isFalse);
        expect(result.modelReplyUsed, isFalse);
      },
    );

    test('14 negação com pendência: resposta exata pela ponta', () async {
      final memory = gatewayWithPendingAuthorization(caps: fullCaps).memory;

      final result = await pipeline(memory: memory).process('não');

      expect(result.replyText, denialReply);
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      expect(memory.state.pendingAuthorization, isFalse);
    });

    test(
      '15 ordem pela ponta: a negação vence o gate de equipamentos',
      () async {
        final memory = gatewayWithPendingAuthorization(caps: fullCaps).memory;

        final result = await pipeline(
          memory: memory,
        ).process('não, não vou dar baixa no equipamento');

        expect(result.replyText, denialReply);
      },
    );

    test('16 turno comum continua chegando ao pipeline', () async {
      final result = await pipeline().process('Como está minha agenda?');

      expect(result.replyText, isNotEmpty);
      expect(result.correlationId, startsWith('play-1-'));
    });
  });
}
